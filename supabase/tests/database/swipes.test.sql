-- Swipes and matches: one row per pair, privacy of choices, swipe() rules.
-- Simultaneous swipes cannot be tested inside one transaction; see
-- supabase/tests/concurrency/swipe.sh.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(30);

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

-- A < B < C < D as uuids, so A is always "low" against the others.
-- E has an account but no profile.
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'c@sportify.test'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'd@sportify.test'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'e@sportify.test');

insert into public.profiles (id, username, display_name) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_a', 'A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'user_b', 'B'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'user_c', 'C'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'user_d', 'D');

-- ---------------------------------------------------------------------------
-- Schema
-- ---------------------------------------------------------------------------

select is(
  (select count(*)::int from pg_class
    where relnamespace = 'public'::regnamespace and relname = 'swipes' and relrowsecurity),
  1,
  'RLS is enabled on swipes'
);

-- The app calls swipe() by argument name over the API. The same names are pinned on
-- the Dart side in app/test/features/swipe/swipe_repository_test.dart.
select is(
  (select proargnames from pg_proc where proname = 'swipe' and pronamespace = 'public'::regnamespace),
  array['p_target_id', 'p_choice'],
  'swipe declares the argument names the app sends'
);

-- ---------------------------------------------------------------------------
-- A likes B first, B likes back
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select is(public.swipe('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'like'), false, 'a first like is not a match');

reset role;
select is(
  (select low_choice::text from public.swipes
    where user_low = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' and user_high = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  'like',
  'the pair is stored with the smaller user id first'
);
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select is_empty(
  $$ select user_low from public.swipes $$,
  'a user cannot see that they have liked someone who has not liked back'
);

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is_empty(
  $$ select user_low from public.swipes $$,
  'a user cannot see that someone liked them before they decide'
);

select is(public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'like'), true, 'a mutual like is a match');

select is(
  (select count(*)::int from public.swipes where matched_at is not null),
  1,
  'both users can read their match'
);

select throws_ok(
  $$ select low_choice from public.swipes $$,
  '42501', null, 'the choices themselves are never readable by clients'
);

reset role;
select is(
  (select count(*)::int from public.swipes
    where user_low = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' and user_high = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  1,
  'the pair has exactly one row'
);
create temp table first_match as
  select matched_at from public.swipes where user_low = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

-- ---------------------------------------------------------------------------
-- Retries, changed minds, invalid targets
-- ---------------------------------------------------------------------------

select is(public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'like'), true, 'repeating a swipe returns the same result');

select is(public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'pass'), true, 'the first decision is final: a later pass changes nothing');

reset role;
select is(
  (select count(*)::int from public.swipes s, first_match f
    where s.user_low = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' and s.matched_at = f.matched_at and s.high_choice = 'like'),
  1,
  'repeating swipes keeps the original match time and choice'
);
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ select public.swipe('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'like') $$,
  '23514', null, 'a user cannot swipe on themselves'
);

select throws_ok(
  $$ select public.swipe('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'like') $$,
  '23503', null, 'a user cannot swipe on someone without a profile'
);

select pg_temp.act_as('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');

select throws_ok(
  $$ select public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'like') $$,
  '23503', null, 'a user without a profile cannot swipe'
);

-- ---------------------------------------------------------------------------
-- A pass blocks a match; the higher id can swipe first
-- ---------------------------------------------------------------------------

select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');

select is(public.swipe('dddddddd-dddd-dddd-dddd-dddddddddddd', 'pass'), false, 'a pass is not a match');

select pg_temp.act_as('dddddddd-dddd-dddd-dddd-dddddddddddd');

select is(public.swipe('cccccccc-cccc-cccc-cccc-cccccccccccc', 'like'), false, 'a like after a pass is not a match');

-- D (the higher id) swipes first on a fresh pair, then A answers.
select is(public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'like'), false, 'the higher id can swipe first');

reset role;
select is(
  (select high_choice::text || '/' || coalesce(low_choice::text, 'none') from public.swipes
    where user_low = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' and user_high = 'dddddddd-dddd-dddd-dddd-dddddddddddd'),
  'like/none',
  'that swipe is stored on the high side of the same normalized pair'
);
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select is(public.swipe('dddddddd-dddd-dddd-dddd-dddddddddddd', 'like'), true, 'the answer completes the match whichever side swiped first');

-- ---------------------------------------------------------------------------
-- Privacy and direct access
-- ---------------------------------------------------------------------------

-- C has no match with anyone, even though A-B and A-D are matched.
select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');

select is_empty($$ select user_low from public.swipes $$, 'a user cannot see other people''s matches');

select throws_ok(
  $$ insert into public.swipes (user_low, user_high, low_choice, high_choice, matched_at)
     values ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'like', 'like', now()) $$,
  '42501', null, 'clients cannot insert a match directly'
);

select throws_ok(
  $$ update public.swipes set matched_at = now() $$,
  '42501', null, 'clients cannot update swipes directly'
);

select throws_ok(
  $$ delete from public.swipes $$,
  '42501', null, 'clients cannot delete swipes directly'
);

select pg_temp.act_as_anon();

select throws_ok(
  $$ select public.swipe('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'like') $$,
  '42501', null, 'signed-out users cannot swipe'
);

select throws_ok(
  $$ select user_low from public.swipes $$,
  '42501', null, 'signed-out users cannot read swipes'
);

-- ---------------------------------------------------------------------------
-- Database-level rules that hold even for the table owner
-- ---------------------------------------------------------------------------

reset role;

select throws_ok(
  $$ insert into public.swipes (user_low, user_high, low_choice)
     values ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'like') $$,
  '23514', null, 'a pair must be stored smaller id first'
);

select throws_ok(
  $$ insert into public.swipes (user_low, user_high, low_choice, high_choice)
     values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'like', 'like') $$,
  '23514', null, 'matched_at must be set exactly when both users liked'
);

-- ---------------------------------------------------------------------------
-- Account deletion
-- ---------------------------------------------------------------------------

delete from auth.users where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

select is(
  (select count(*)::int from public.swipes
    where 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' in (user_low, user_high)),
  0,
  'deleting an account removes its swipes and matches'
);

select * from finish();
rollback;
