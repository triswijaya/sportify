-- Push notifications: which devices belong to whom, and which messages were already pushed.
-- The notifications themselves are sent by the send-push Edge Function
-- (supabase/functions/send-push), which reads these tables with the service key.

-- ---------------------------------------------------------------------------
-- device_tokens
--
-- One row per installed app, as Firebase Cloud Messaging knows it. Written only by
-- register_device_token() and unregister_device_token(); a person can read their own.
-- The token is the key: a phone that is signed into another account moves to that account
-- instead of getting notifications for two people.
-- ---------------------------------------------------------------------------

create table public.device_tokens (
  token       text primary key check (char_length(token) between 20 and 4096),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  platform    text not null check (platform in ('android', 'ios')),
  updated_at  timestamptz not null default now()
);

comment on table public.device_tokens is 'Push notification tokens of signed-in devices. Written only through register_device_token().';

create index device_tokens_user_idx on public.device_tokens (user_id, updated_at desc);

create function public.register_device_token(p_token text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- clock_timestamp(), not now(): several registrations in one transaction must still be ordered.
  insert into public.device_tokens (token, user_id, platform, updated_at)
  values (p_token, v_uid, p_platform, clock_timestamp())
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = excluded.updated_at;

  -- A person has a few devices, not hundreds: keep the 10 most recently used.
  delete from public.device_tokens
   where user_id = v_uid
     and token not in (
       select token from public.device_tokens
        where user_id = v_uid
        order by updated_at desc, token
        limit 10
     );
end;
$$;

-- Removing a token that is not mine, or does not exist, changes nothing.
create function public.unregister_device_token(p_token text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  delete from public.device_tokens where token = p_token and user_id = auth.uid();
end;
$$;

-- ---------------------------------------------------------------------------
-- push_log
--
-- Which messages already caused notifications, so a request that is repeated sends them
-- only once. Only the server touches it.
-- ---------------------------------------------------------------------------

create table public.push_log (
  kind        text not null check (kind in ('game_message', 'direct_message')),
  message_id  uuid not null,
  sent_at     timestamptz not null default now(),
  primary key (kind, message_id)
);

comment on table public.push_log is 'Messages that were already pushed. Used only by the send-push Edge Function.';

-- ---------------------------------------------------------------------------
-- Privileges and RLS
-- ---------------------------------------------------------------------------

revoke all on table public.device_tokens, public.push_log from anon, authenticated;
grant select on table public.device_tokens to authenticated;

revoke execute on function public.register_device_token(text, text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;
revoke execute on function public.unregister_device_token(text) from public, anon;
grant execute on function public.unregister_device_token(text) to authenticated;

alter table public.device_tokens enable row level security;
alter table public.push_log enable row level security;

create policy "People read their own devices"
  on public.device_tokens for select
  to authenticated
  using (user_id = (select auth.uid()));

-- push_log has no policy and no grant: only the service role, which bypasses RLS, reads it.
