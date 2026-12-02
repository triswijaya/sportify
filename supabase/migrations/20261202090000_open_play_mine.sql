-- "My Games" asked the server for the next 50 games and kept the ones the person had joined on the phone, so a
-- game of theirs further off than the 50th was never shown. The server now filters by membership itself, before
-- the limit. Builds on 20261110033500_open_play_list.sql.

-- A new parameter changes the function's identity, so the old one is replaced, not overloaded. Calls that
-- pass only the sport (or nothing) keep working through the defaults.
drop function public.open_plays_upcoming(text);

create function public.open_plays_upcoming(p_sport text default null, p_mine boolean default false)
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
    -- p_mine only narrows to the caller's own games. The host is a participant too (a trigger adds them).
    and (
      not coalesce(p_mine, false)
      or exists (
        select 1 from public.open_play_participants p
         where p.open_play_id = o.id and p.profile_id = auth.uid()
      )
    )
  order by o.starts_at, o.id
  limit 50
$$;

revoke execute on function public.open_plays_upcoming(text, boolean) from public, anon;
grant execute on function public.open_plays_upcoming(text, boolean) to authenticated;
