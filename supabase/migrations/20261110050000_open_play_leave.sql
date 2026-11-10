-- Leaving an open play.
-- Builds on 20261109064513_open_play.sql, which explains the error codes.

-- ---------------------------------------------------------------------------
-- leave_open_play(): the only way out of a game
--
-- Errors, in addition to OP002 and OP003 from join_open_play():
--   OP004 the host cannot leave (cancelling the game is a separate action).
--
-- Leaving a game I am not in succeeds without changes, so a retried request is
-- safe. A game that has started cannot be left: the line-up is what it was.
-- ---------------------------------------------------------------------------

create function public.leave_open_play(p_open_play_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_play public.open_plays;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- The same lock join_open_play() takes, so a leave and a join to the same game
  -- are never interleaved: the join that follows sees the freed slot.
  select * into v_play
    from public.open_plays
    where id = p_open_play_id
    for no key update;

  if not found then
    raise exception 'open play not found' using errcode = 'OP003';
  end if;

  if v_play.host_id = v_uid then
    raise exception 'the host cannot leave' using errcode = 'OP004';
  end if;

  if not exists (
    select 1 from public.open_play_participants
    where open_play_id = p_open_play_id and profile_id = v_uid
  ) then
    return;
  end if;

  if v_play.starts_at <= now() then
    raise exception 'open play already started' using errcode = 'OP002';
  end if;

  delete from public.open_play_participants
    where open_play_id = p_open_play_id and profile_id = v_uid;
end;
$$;

revoke execute on function public.leave_open_play(uuid) from public, anon;
grant execute on function public.leave_open_play(uuid) to authenticated;
