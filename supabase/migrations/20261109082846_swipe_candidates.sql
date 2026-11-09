-- Who to show next in the swipe deck.
-- Builds on 20261109071127_swipes.sql, whose choices are private.

-- ---------------------------------------------------------------------------
-- swipe_candidates(limit, sport)
--
-- Returns other people's public profile data, best matches first, leaving out
-- everyone the caller has already swiped on. It is SECURITY DEFINER because the
-- "already swiped" check reads swipes, which clients cannot read. Someone who
-- has liked the caller is shown like anyone else; nothing in the answer tells
-- the difference, so "who liked me" cannot be read from the deck.
--
-- Score (0 to 100), the two parts of the matching score we have data for:
--   60 points  shared sports: shared / the larger of the two sport counts
--   40 points  skill closeness on shared sports: 1 - average level gap / 3
--              (gap measured on beginner < intermediate < advanced < pro;
--               with no shared sport this part is half, 20 points)
-- Location and play style are not scored: they need data we do not store yet
-- (ADR 0002 keeps location private until safe distances exist).
-- ---------------------------------------------------------------------------

create function public.swipe_candidates(p_limit int default 20, p_sport text default null)
returns table (
  id            uuid,
  username      text,
  display_name  text,
  bio           text,
  goals         public.play_goal[],
  sports        jsonb,
  score         int
)
language sql
security definer
set search_path = ''
as $$
  with me as (
    select auth.uid() as uid
  ),
  mine as (
    select count(*) as n from public.profile_sports ps, me where ps.profile_id = me.uid
  ),
  candidates as (
    select
      p.id, p.username, p.display_name, p.bio, p.goals,
      coalesce((
        select jsonb_agg(
                 jsonb_build_object('sport', s.slug, 'name', s.name, 'level', ps.skill_level)
                 order by s.sort_order)
          from public.profile_sports ps
          join public.sports s on s.slug = ps.sport_slug
         where ps.profile_id = p.id
      ), '[]'::jsonb) as sports,
      round(
        60 * coalesce(c.common::numeric / nullif(greatest(mine.n, c.theirs), 0), 0)
        + 40 * case when c.common = 0 then 0.5 else 1 - c.avg_gap / 3 end
      )::int as score
    from public.profiles p
    cross join me
    cross join mine
    cross join lateral (
      select
        count(*)                         as theirs,
        count(m.sport_slug)              as common,
        avg(abs(array_position(r.scale, t.skill_level) - array_position(r.scale, m.skill_level))) as avg_gap
      from public.profile_sports t
      left join public.profile_sports m
             on m.profile_id = me.uid and m.sport_slug = t.sport_slug
      cross join (select enum_range(null::public.skill_level) as scale) r
      where t.profile_id = p.id
    ) c
    where p.id <> me.uid
      -- Left out once the caller has decided, whichever side of the pair they are.
      and not exists (
        select 1 from public.swipes sw
         where sw.user_low = least(me.uid, p.id)
           and sw.user_high = greatest(me.uid, p.id)
           and case when me.uid < p.id then sw.low_choice else sw.high_choice end is not null
      )
      and (p_sport is null or exists (
        select 1 from public.profile_sports f
         where f.profile_id = p.id and f.sport_slug = p_sport
      ))
  )
  select cand.id, cand.username, cand.display_name, cand.bio, cand.goals, cand.sports, cand.score
    from candidates cand
   -- Random among equals, so the same top people are not always first.
   order by cand.score desc, random()
   limit least(greatest(coalesce(p_limit, 20), 1), 50)
$$;

revoke execute on function public.swipe_candidates(int, text) from public, anon;
grant execute on function public.swipe_candidates(int, text) to authenticated;
