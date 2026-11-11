-- What a host can do with their own game: change it, or cancel it.
-- Builds on 20261109064513_open_play.sql, which explains the error codes.
--
-- Errors, in addition to OP002 (already started) and OP003 (not found):
--   OP005 the caller is not the host
--   OP006 the new capacity is below the players already in
--   OP007 the new start time is not in the future
--
-- Both functions take the same row lock as join_open_play() and leave_open_play(), so an edit
-- or a cancel never interleaves with a join: a lowered capacity is checked against the real
-- player count, and nobody can join a game while it is being cancelled.

-- ---------------------------------------------------------------------------
-- update_open_play(): title, start, venue and capacity. The sport stays: people joined
-- a game of that sport.
-- ---------------------------------------------------------------------------

create function public.update_open_play(
  p_open_play_id uuid,
  p_title        text,
  p_starts_at    timestamptz,
  p_venue_name   text,
  p_max_players  int
)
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

  select * into v_play
    from public.open_plays
    where id = p_open_play_id
    for no key update;

  if not found then
    raise exception 'open play not found' using errcode = 'OP003';
  end if;

  if v_play.host_id <> v_uid then
    raise exception 'only the host can change this game' using errcode = 'OP005';
  end if;

  if v_play.starts_at <= now() then
    raise exception 'open play already started' using errcode = 'OP002';
  end if;

  if p_starts_at <= now() then
    raise exception 'the start time must be in the future' using errcode = 'OP007';
  end if;

  if p_max_players < (select count(*) from public.open_play_participants where open_play_id = p_open_play_id) then
    raise exception 'capacity is below the players already in' using errcode = 'OP006';
  end if;

  -- The column checks (length, 2 to 100 players) answer with 23514, as when creating.
  update public.open_plays
    set title = p_title,
        starts_at = p_starts_at,
        venue_name = p_venue_name,
        max_players = p_max_players
    where id = p_open_play_id;
end;
$$;

-- ---------------------------------------------------------------------------
-- cancel_open_play(): removes the game and, with it, its players (on delete cascade).
-- A game that has started is a record of what happened and stays.
-- ---------------------------------------------------------------------------

create function public.cancel_open_play(p_open_play_id uuid)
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

  select * into v_play
    from public.open_plays
    where id = p_open_play_id
    for no key update;

  if not found then
    raise exception 'open play not found' using errcode = 'OP003';
  end if;

  if v_play.host_id <> v_uid then
    raise exception 'only the host can cancel this game' using errcode = 'OP005';
  end if;

  if v_play.starts_at <= now() then
    raise exception 'open play already started' using errcode = 'OP002';
  end if;

  delete from public.open_plays where id = p_open_play_id;
end;
$$;

revoke execute on function public.update_open_play(uuid, text, timestamptz, text, int) from public, anon;
grant execute on function public.update_open_play(uuid, text, timestamptz, text, int) to authenticated;
revoke execute on function public.cancel_open_play(uuid) from public, anon;
grant execute on function public.cancel_open_play(uuid) to authenticated;
