-- Profiles, sports catalog and profile_sports: constraints, privileges and RLS.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(27);

-- ---------------------------------------------------------------------------
-- Helpers: act as a signed-in user, as anon, or back as the test owner.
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

-- Two users: A (Tris) and B (Budi).
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test');

-- ---------------------------------------------------------------------------
-- Schema
-- ---------------------------------------------------------------------------

select is(
  (select count(*)::int from pg_class
    where relnamespace = 'public'::regnamespace
      and relname in ('sports', 'profiles', 'profile_sports')
      and relrowsecurity),
  3,
  'RLS is enabled on every table'
);

select is((select count(*)::int from public.sports), 12, 'sports catalog is seeded');

select ok('beginner'::public.skill_level < 'pro'::public.skill_level, 'skill levels are ordered');

-- ---------------------------------------------------------------------------
-- Profiles as user A
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select lives_ok(
  $$ insert into public.profiles (username, display_name) values ('tris', 'Tris') $$,
  'a user can create their profile'
);

select is(
  (select id from public.profiles where username = 'tris'),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
  'the profile id defaults to the signed-in user'
);

select throws_ok(
  $$ insert into public.profiles (id, username, display_name)
     values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'fake_budi', 'Budi') $$,
  '42501',
  null,
  'a user cannot create a profile for someone else'
);

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('tris_two', 'Tris') $$,
  '23505',
  null,
  'a user cannot have two profiles'
);

select lives_ok(
  $$ insert into public.profile_sports (sport_slug, skill_level) values ('running', 'beginner') $$,
  'a user can add a sport to their profile'
);

-- ---------------------------------------------------------------------------
-- Validation, as user B (no profile yet)
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('Budi', 'Budi') $$,
  '23514', null, 'usernames must be lowercase'
);

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('bu', 'Budi') $$,
  '23514', null, 'usernames need at least 3 characters'
);

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('tris', 'Budi') $$,
  '23505', null, 'usernames are unique'
);

select throws_ok(
  $$ insert into public.profiles (username, display_name) values ('budi', '  Budi ') $$,
  '23514', null, 'display names cannot have surrounding spaces'
);

select throws_ok(
  $$ insert into public.profiles (username, display_name, bio) values ('budi', 'Budi', '') $$,
  '23514', null, 'an empty bio must be null, not an empty string'
);

select lives_ok(
  $$ insert into public.profiles (username, display_name, bio) values ('budi', 'Budi', 'Main badminton tiap Sabtu') $$,
  'a valid profile is accepted'
);

-- ---------------------------------------------------------------------------
-- Reading and writing other people's data, as user B
-- ---------------------------------------------------------------------------

select is((select count(*)::int from public.profiles), 2, 'signed-in users can read all profiles');

select is_empty(
  $$ update public.profiles set display_name = 'Hacked'
     where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' returning id $$,
  'a user cannot update someone else''s profile'
);

select throws_ok(
  $$ update public.profiles set updated_at = '2000-01-01' where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb' $$,
  '42501', null, 'clients cannot set updated_at'
);

select throws_ok(
  $$ delete from public.profiles where id = 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb' $$,
  '42501', null, 'clients cannot delete profiles directly'
);

select lives_ok(
  $$ insert into public.profile_sports (sport_slug, skill_level) values ('badminton', 'intermediate') $$,
  'user B can add a sport'
);

select throws_ok(
  $$ insert into public.profile_sports (profile_id, sport_slug, skill_level)
     values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'tennis', 'pro') $$,
  '42501', null, 'a user cannot add sports to someone else''s profile'
);

select throws_ok(
  $$ insert into public.profile_sports (sport_slug, skill_level) values ('tennis', 'expert') $$,
  '22P02', null, 'skill level must be one of the defined levels'
);

select is_empty(
  $$ delete from public.profile_sports
     where profile_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa' returning profile_id $$,
  'a user cannot remove someone else''s sports'
);

select throws_ok(
  $$ insert into public.sports (slug, name) values ('quidditch', 'Quidditch') $$,
  '42501', null, 'clients cannot change the sports catalog'
);

-- A retired sport can no longer be picked.
reset role;
update public.sports set is_active = false where slug = 'golf';
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ insert into public.profile_sports (sport_slug, skill_level) values ('golf', 'beginner') $$,
  '42501', null, 'a retired sport cannot be added'
);

-- ---------------------------------------------------------------------------
-- Anonymous (signed-out) access
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();

select throws_ok(
  $$ select * from public.profiles $$,
  '42501', null, 'signed-out users cannot read profiles'
);

select throws_ok(
  $$ select * from public.profile_sports $$,
  '42501', null, 'signed-out users cannot read profile sports'
);

-- ---------------------------------------------------------------------------
-- Account deletion
-- ---------------------------------------------------------------------------

reset role;
delete from auth.users where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

select is(
  (select count(*)::int from public.profiles where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa')
  + (select count(*)::int from public.profile_sports where profile_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  0,
  'deleting an account removes its profile and sports'
);

select * from finish();
rollback;
