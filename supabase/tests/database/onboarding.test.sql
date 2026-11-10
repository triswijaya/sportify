-- complete_onboarding(): the only way to create a profile, all or nothing.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(23);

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

-- A fixed identity, so each failing case only varies sports and goals.
create function pg_temp.try_onboard(sports jsonb, goals public.play_goal[]) returns void
language sql as $$
  select public.complete_onboarding('budi', 'Budi', null, sports, goals)
$$;

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'c@sportify.test');

-- The app calls this function by argument name over the API. The same list is
-- pinned on the Dart side in app/test/features/profile/profile_repository_test.dart,
-- so renaming an argument on one side breaks a test on the other.
select is(
  (select proargnames from pg_proc
    where proname = 'complete_onboarding' and pronamespace = 'public'::regnamespace),
  array['p_username', 'p_display_name', 'p_bio', 'p_sports', 'p_goals'],
  'complete_onboarding declares the argument names the app sends'
);

-- ---------------------------------------------------------------------------
-- A completes onboarding
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select lives_ok(
  $$ select public.complete_onboarding(
       'tris', 'Tris', 'Main badminton tiap Sabtu',
       '[{"sport":"badminton","level":"intermediate"},{"sport":"running","level":"beginner"}]',
       array['host_games','get_fitter','get_fitter']::public.play_goal[]) $$,
  'a user can complete onboarding'
);

select is(
  (select username || '/' || display_name || '/' || bio from public.profiles
    where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  'tris/Tris/Main badminton tiap Sabtu',
  'the profile is created for the signed-in user'
);

select is(
  (select skill_level::text from public.profile_sports
    where profile_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' and sport_slug = 'badminton'),
  'intermediate',
  'each sport keeps its own level'
);

select is(
  (select count(*)::int from public.profile_sports where profile_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  2,
  'every chosen sport is saved'
);

select is(
  (select goals::text from public.profiles where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  '{get_fitter,host_games}',
  'goals are stored without duplicates'
);

select throws_ok(
  $$ select public.complete_onboarding('tris_two', 'Tris', null,
       '[{"sport":"tennis","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  'ON001', null, 'onboarding cannot be completed twice'
);

-- ---------------------------------------------------------------------------
-- B: every refusal leaves nothing behind
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ select public.complete_onboarding('tris', 'Budi', null,
       '[{"sport":"cycling","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  '23505', null, 'a taken username is refused'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"quidditch","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'an unknown sport is refused'
);

select is(
  (select count(*)::int from public.profiles where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  0,
  'a refused sport leaves no profile behind (all or nothing)'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[]', array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'at least one sport is required'
);

select throws_ok(
  $$ select pg_temp.try_onboard(
       '[{"sport":"cycling","level":"beginner"},{"sport":"tennis","level":"beginner"},{"sport":"padel","level":"beginner"},{"sport":"gym","level":"beginner"}]',
       array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'at most three sports are allowed'
);

select throws_ok(
  $$ select pg_temp.try_onboard(
       '[{"sport":"cycling","level":"beginner"},{"sport":"cycling","level":"pro"}]',
       array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'the same sport cannot be chosen twice'
);

-- A retired sport can no longer be chosen.
reset role;
update public.sports set is_active = false where slug = 'golf';
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"golf","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'a retired sport is refused'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"cycling","level":"expert"}]', array['just_for_fun']::public.play_goal[]) $$,
  '22P02', null, 'a level outside the defined scale is refused'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"cycling"}]', array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'every sport needs a level'
);

select throws_ok(
  $$ select pg_temp.try_onboard('{"sport":"cycling","level":"beginner"}', array['just_for_fun']::public.play_goal[]) $$,
  'ON002', null, 'sports must be a list'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"cycling","level":"beginner"}]', array[]::public.play_goal[]) $$,
  'ON003', null, 'at least one goal is required'
);

select throws_ok(
  $$ select pg_temp.try_onboard('[{"sport":"cycling","level":"beginner"}]', null) $$,
  'ON003', null, 'a missing goal list is refused'
);

select lives_ok(
  $$ select pg_temp.try_onboard('[{"sport":"cycling","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  'after every refusal, a clean attempt with the same username works'
);

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------

select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('carl', 'Carl') $$,
  '42501', null, 'clients cannot create a profile directly, only through onboarding'
);

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select throws_ok(
  $$ update public.profiles set goals = '{}' where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' $$,
  '42501', null, 'clients cannot change goals directly'
);

select pg_temp.act_as_anon();

select throws_ok(
  $$ select public.complete_onboarding('anon_user', 'Anon', null,
       '[{"sport":"cycling","level":"beginner"}]', array['just_for_fun']::public.play_goal[]) $$,
  '42501', null, 'signed-out users cannot complete onboarding'
);

select * from finish();
rollback;
