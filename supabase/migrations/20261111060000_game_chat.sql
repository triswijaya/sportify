-- Game chat: one conversation per open play, for the people in it.
-- Builds on 20261109064513_open_play.sql (who is in a game) and mirrors
-- 20261110023105_chat.sql (how messages are stored and sent).

-- ---------------------------------------------------------------------------
-- game_messages
--
-- Rows are written only by send_game_message(), never by clients, and never changed.
-- They go away with their game (cancelled) or their sender (account deleted).
-- ---------------------------------------------------------------------------

create table public.game_messages (
  id            uuid primary key default gen_random_uuid(),
  -- Strict order. created_at can tie or be skewed; seq cannot.
  seq           bigint generated always as identity unique,
  open_play_id  uuid not null references public.open_plays (id) on delete cascade,
  sender_id     uuid not null references public.profiles (id) on delete cascade,
  body          text not null check (body = btrim(body) and char_length(body) between 1 and 2000),
  -- Chosen by the sender's device. Sending the same client_id twice stores one message,
  -- so a request that is retried after a dropped connection cannot post twice.
  client_id     uuid not null,
  created_at    timestamptz not null default now(),
  unique (sender_id, client_id)
);

comment on table public.game_messages is 'Chat messages of an open play. Written only through send_game_message().';

-- Reading a game's chat in order.
create index game_messages_game_idx on public.game_messages (open_play_id, seq);

-- ---------------------------------------------------------------------------
-- send_game_message()
--
--   GC001 the caller is not in the game. A game that does not exist answers the same,
--         so the error reveals nothing about which games exist.
-- An empty or too long text fails with the table's check (23514).
-- ---------------------------------------------------------------------------

create function public.send_game_message(p_open_play_id uuid, p_body text, p_client_id uuid)
returns public.game_messages
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
  v_row public.game_messages;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  if not exists (
    select 1 from public.open_play_participants
     where open_play_id = p_open_play_id and profile_id = v_uid
  ) then
    raise exception 'you can only write in a game you are in' using errcode = 'GC001';
  end if;

  insert into public.game_messages (open_play_id, sender_id, body, client_id)
  values (p_open_play_id, v_uid, btrim(p_body), p_client_id)
  on conflict (sender_id, client_id) do nothing
  returning * into v_row;

  -- A retry: nothing was inserted, so return what the first send stored. The first
  -- send wins; a retry cannot change the text.
  if v_row.id is null then
    select * into v_row from public.game_messages where sender_id = v_uid and client_id = p_client_id;
  end if;

  return v_row;
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges and RLS: people in a game can read its chat and nothing else. Leaving a
-- game ends access to its chat, including what was said before.
-- ---------------------------------------------------------------------------

revoke all on table public.game_messages from anon, authenticated;
grant select on table public.game_messages to authenticated;

revoke execute on function public.send_game_message(uuid, text, uuid) from public, anon;
grant execute on function public.send_game_message(uuid, text, uuid) to authenticated;

alter table public.game_messages enable row level security;

create policy "People in a game can read its messages"
  on public.game_messages for select
  to authenticated
  using (
    exists (
      select 1 from public.open_play_participants p
       where p.open_play_id = game_messages.open_play_id
         and p.profile_id = (select auth.uid())
    )
  );

-- Realtime: subscribers receive new messages as they are inserted. Realtime applies the
-- policy above, so each subscriber only receives the chats of games they are in.
alter publication supabase_realtime add table public.game_messages;
