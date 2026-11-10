-- Chat: messages between two people who matched.
-- Builds on 20261109071127_swipes.sql: a conversation is a matched pair.

-- ---------------------------------------------------------------------------
-- messages
--
-- Rows are written only by send_message(), never by clients, and never changed.
-- ---------------------------------------------------------------------------

create table public.messages (
  id          uuid primary key default gen_random_uuid(),
  -- Strict order within a conversation. created_at can tie or be skewed; seq cannot.
  seq         bigint generated always as identity unique,
  -- The conversation is the matched pair, stored smaller id first, as in swipes.
  user_low    uuid not null,
  user_high   uuid not null,
  sender_id   uuid not null references public.profiles (id) on delete cascade,
  body        text not null check (body = btrim(body) and char_length(body) between 1 and 2000),
  -- Chosen by the sender's device. Sending the same client_id twice stores one message,
  -- so a request that is retried after a dropped connection cannot post twice.
  client_id   uuid not null,
  created_at  timestamptz not null default now(),
  foreign key (user_low, user_high) references public.swipes (user_low, user_high) on delete cascade,
  check (sender_id in (user_low, user_high)),
  unique (sender_id, client_id)
);

comment on table public.messages is 'Chat messages between two matched users. Written only through send_message().';

-- Reading a conversation, and finding its latest message.
create index messages_conversation_idx on public.messages (user_low, user_high, seq);

-- ---------------------------------------------------------------------------
-- send_message()
--
-- Errors use their own SQLSTATE so the app maps them without parsing text:
--   CH001 not a match (this also covers yourself and strangers).
-- An empty or too long text fails with the table's check (23514).
-- ---------------------------------------------------------------------------

create function public.send_message(p_to uuid, p_body text, p_client_id uuid)
returns public.messages
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_low  uuid;
  v_high uuid;
  v_row  public.messages;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  v_low := least(v_uid, p_to);
  v_high := greatest(v_uid, p_to);

  if p_to is null or p_to = v_uid or not exists (
    select 1 from public.swipes
     where user_low = v_low and user_high = v_high and matched_at is not null
  ) then
    raise exception 'you can only message someone you matched with' using errcode = 'CH001';
  end if;

  insert into public.messages (user_low, user_high, sender_id, body, client_id)
  values (v_low, v_high, v_uid, btrim(p_body), p_client_id)
  on conflict (sender_id, client_id) do nothing
  returning * into v_row;

  -- A retry: nothing was inserted, so return what the first send stored. The first
  -- send wins; a retry cannot change the text or the recipient.
  if v_row.id is null then
    select * into v_row from public.messages where sender_id = v_uid and client_id = p_client_id;
  end if;

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- my_conversations(): the caller's matches, with the latest message of each,
-- most recent activity first. It runs with the caller's own rights, so the
-- rules on swipes and messages apply as they do everywhere else.
-- ---------------------------------------------------------------------------

create function public.my_conversations()
returns table (
  other_id      uuid,
  username      text,
  display_name  text,
  matched_at    timestamptz,
  last_body     text,
  last_at       timestamptz,
  last_sender   uuid
)
language sql
stable
set search_path = ''
as $$
  select o.id, o.username, o.display_name, s.matched_at, m.body, m.created_at, m.sender_id
    from public.swipes s
    cross join (select auth.uid() as me) u
    join public.profiles o on o.id = case when s.user_low = u.me then s.user_high else s.user_low end
    left join lateral (
      select body, created_at, sender_id
        from public.messages
       where user_low = s.user_low and user_high = s.user_high
       order by seq desc
       limit 1
    ) m on true
   where s.matched_at is not null and u.me in (s.user_low, s.user_high)
   order by coalesce(m.created_at, s.matched_at) desc, o.username
$$;

-- ---------------------------------------------------------------------------
-- Privileges and RLS: clients can read their own conversations and nothing else.
-- ---------------------------------------------------------------------------

revoke all on table public.messages from anon, authenticated;
grant select on table public.messages to authenticated;

revoke execute on function public.send_message(uuid, text, uuid) from public, anon;
grant execute on function public.send_message(uuid, text, uuid) to authenticated;
revoke execute on function public.my_conversations() from public, anon;
grant execute on function public.my_conversations() to authenticated;

alter table public.messages enable row level security;

create policy "People in a match can read its messages"
  on public.messages for select
  to authenticated
  using ((select auth.uid()) in (user_low, user_high));

-- Realtime: subscribers receive new messages as they are inserted. Realtime applies
-- the policy above, so each subscriber only receives messages from their own matches.
alter publication supabase_realtime add table public.messages;
