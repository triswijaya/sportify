-- swipe_candidates(): who to show next, and what must never leak.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(12);

-- Start from an empty user table. The whole file runs in one transaction that is
-- rolled back at the end, so nothing is lost; the tests just never depend on
-- what happens to be in the local dev database.
delete from auth.users;

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------

create function pg_temp.act_as(uid uuid) returns void
language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  select set_config('role', 'authenticated', true);
$$;

create function pg_temp.act_as_anon() returns void
language sql as $$
  select set_config('request.jwt.claims', '{"role":"anon"}', true);
  select set_config('role', 'anon', true);
$$;

-- The caller is M. P has a lower id than M and Q, R, S have higher ids, so both
-- sides of the normalized pair get exercised.
--   P: same sports and levels as M        -> score 100
--   Q: badminton at a higher level        -> half the sports in common, one level apart -> 57
--   R: tennis only (nothing in common)    -> 20
--   S: no sports at all                   -> 20
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'p@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'm@sportify.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'q@sportify.test'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'r@sportify.test'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 's@sportify.test');

insert into public.profiles (id, username, display_name, goals) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_p', 'P', '{get_fitter}'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'user_m', 'M', '{just_for_fun}'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'user_q', 'Q', '{host_games}'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'user_r', 'R', '{stay_active}'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'user_s', 'S', '{others}');

insert into public.profile_sports (profile_id, sport_slug, skill_level) values
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'badminton', 'intermediate'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'running',   'beginner'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'badminton', 'intermediate'),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'running',   'beginner'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'badminton', 'advanced'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'tennis',    'beginner');

-- ---------------------------------------------------------------------------
-- What the caller sees
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is(
  (select array_agg(username order by username) from public.swipe_candidates()),
  array['user_p', 'user_q', 'user_r', 'user_s'],
  'everyone except the caller is a candidate'
);

select is(
  (select array_agg(username) from (select username from public.swipe_candidates() limit 2) t),
  array['user_p', 'user_q'],
  'the best matches come first'
);

select is(
  (select array_agg(score order by username) from public.swipe_candidates()),
  array[100, 57, 20, 20],
  'the score rewards shared sports and close levels'
);

select is(
  (select sports->0 from public.swipe_candidates() where username = 'user_p'),
  '{"sport":"badminton","name":"Badminton","level":"intermediate"}'::jsonb,
  'each candidate carries their sports with name and level, in catalog order'
);

-- Locks the shape of the answer: a new column must be added here on purpose,
-- so nothing that reveals who liked whom can slip in unnoticed.
select is(
  (select proargnames from pg_proc where proname = 'swipe_candidates' and pronamespace = 'public'::regnamespace),
  array['p_limit', 'p_sport', 'id', 'username', 'display_name', 'bio', 'goals', 'sports', 'score'],
  'the answer holds public profile data and a score, nothing else'
);

select is(
  (select array_agg(username) from public.swipe_candidates(20, 'tennis')),
  array['user_r'],
  'the sport filter keeps only people who play that sport'
);

select is((select count(*)::int from public.swipe_candidates(2)), 2, 'the limit is respected');

select is((select count(*)::int from public.swipe_candidates(0)), 1, 'a limit below 1 is raised to 1');

-- ---------------------------------------------------------------------------
-- Already decided people disappear, whichever side of the pair the caller is
-- ---------------------------------------------------------------------------

do $$ begin perform public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'pass'); end $$;   -- P has the lower id
do $$ begin perform public.swipe('cccccccc-cccc-cccc-cccc-cccccccccccc', 'like'); end $$;   -- Q has the higher id

select is(
  (select array_agg(username order by username) from public.swipe_candidates()),
  array['user_r', 'user_s'],
  'people the caller already swiped on are not shown again'
);

-- R likes M first; R must still be shown to M, with nothing to tell the difference.
select pg_temp.act_as('dddddddd-dddd-dddd-dddd-dddddddddddd');
do $$ begin perform public.swipe('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'like'); end $$;

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is(
  (select count(*)::int from public.swipe_candidates() where username = 'user_r'),
  1,
  'someone who already liked the caller is still a normal candidate'
);

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------

select throws_ok(
  $$ select * from public.swipes $$,
  '42501', null, 'clients still cannot read swipes directly'
);

select pg_temp.act_as_anon();

select throws_ok(
  $$ select * from public.swipe_candidates() $$,
  '42501', null, 'signed-out users cannot list candidates'
);

select * from finish();
rollback;
