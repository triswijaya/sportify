-- swipe_candidates(): the same answer with much less work.
-- Replaces the function of 20261109082846_swipe_candidates.sql; the signature, the score and the order
-- are unchanged, and so are the grants (create or replace keeps them).
--
-- A load test (supabase/tests/load/load.sh, docs/load-report.md) found this the slowest call by far: it
-- looked up each person's sports one by one and built each list as JSON for everyone in the table, then
-- kept the best 20. Now it scores everyone in one pass over the sports, picks the best, and builds the
-- JSON only for the people it returns.

create or replace function public.swipe_candidates(p_limit int default 20, p_sport text default null)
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
  -- One pass over all sports rows, instead of a lookup per person: per person, how many sports they have, how
  -- many of those the caller shares, and the average level gap on the shared ones.
  overlap as (
    select
      t.profile_id,
      count(*)            as theirs,
      count(m.sport_slug) as common,
      avg(abs(array_position(r.scale, t.skill_level) - array_position(r.scale, m.skill_level))) as avg_gap
    from public.profile_sports t
    cross join me
    left join public.profile_sports m on m.profile_id = me.uid and m.sport_slug = t.sport_slug
    cross join (select enum_range(null::public.skill_level) as scale) r
    group by t.profile_id
  ),
  scored as (
    select
      p.id, p.username, p.display_name, p.bio, p.goals,
      -- Someone with no sports at all has nothing in common: 0 + 20 points, as before.
      round(
        60 * coalesce(coalesce(c.common, 0)::numeric / nullif(greatest(mine.n, coalesce(c.theirs, 0)), 0), 0)
        + 40 * case when coalesce(c.common, 0) = 0 then 0.5 else 1 - c.avg_gap / 3 end
      )::int as score
    from public.profiles p
    cross join me
    cross join mine
    left join overlap c on c.profile_id = p.id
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
  ),
  -- Random among equals, so the same top people are not always first.
  best as (
    select s.*, row_number() over (order by s.score desc, random()) as place
      from scored s
     order by place
     limit least(greatest(coalesce(p_limit, 20), 1), 50)
  )
  select
    b.id, b.username, b.display_name, b.bio, b.goals,
    coalesce((
      select jsonb_agg(
               jsonb_build_object('sport', s.slug, 'name', s.name, 'level', ps.skill_level)
               order by s.sort_order)
        from public.profile_sports ps
        join public.sports s on s.slug = ps.sport_slug
       where ps.profile_id = b.id
    ), '[]'::jsonb) as sports,
    b.score
  from best b
  order by b.place
$$;
