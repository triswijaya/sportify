-- The Open Play tab: upcoming games with how full they are.
-- Builds on 20261109064513_open_play.sql.

-- ---------------------------------------------------------------------------
-- open_plays_upcoming(sport)
--
-- Games that have not started, soonest first. Full games are included, so the
-- app can show them as full instead of having them vanish. It runs with the
-- caller's rights: open plays, participants and profiles are all readable by
-- signed-in users already, so nothing is exposed that a plain select would not.
--
-- players counts the host. joined says whether the caller is in the game.
-- The count is only for display; join_open_play() decides under a lock whether
-- there is room, so a stale number here cannot cause an overbooking.
-- ---------------------------------------------------------------------------

create function public.open_plays_upcoming(p_sport text default null)
returns table (
  id           uuid,
  host_id      uuid,
  host_name    text,
  sport_slug   text,
  sport_name   text,
  title        text,
  starts_at    timestamptz,
  venue_name   text,
  max_players  int,
  players      int,
  joined       boolean
)
language sql
stable
set search_path = ''
as $$
  select
    o.id,
    o.host_id,
    h.display_name,
    o.sport_slug,
    s.name,
    o.title,
    o.starts_at,
    o.venue_name,
    o.max_players::int,
    (select count(*)::int from public.open_play_participants p where p.open_play_id = o.id),
    exists (
      select 1 from public.open_play_participants p
       where p.open_play_id = o.id and p.profile_id = auth.uid()
    )
  from public.open_plays o
  join public.profiles h on h.id = o.host_id
  join public.sports s on s.slug = o.sport_slug
  where o.starts_at > now()
    and (p_sport is null or o.sport_slug = p_sport)
  order by o.starts_at, o.id
  limit 50
$$;

revoke execute on function public.open_plays_upcoming(text) from public, anon;
grant execute on function public.open_plays_upcoming(text) to authenticated;
