-- Open play: constraints, privileges, RLS and join_open_play() rules.
-- Concurrent joins cannot be tested inside one transaction; see
-- supabase/tests/concurrency/join_open_play.sh.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(29);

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

create function pg_temp.game_id(t text) returns uuid
language sql as $$ select id from public.open_plays where title = t $$;

create function pg_temp.players(t text) returns int
language sql as $$
  select count(*)::int from public.open_play_participants where open_play_id = pg_temp.game_id(t)
$$;

-- A hosts. B, C, D join. E has an account but no profile yet.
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
    where relnamespace = 'public'::regnamespace
      and relname in ('open_plays', 'open_play_participants')
      and relrowsecurity),
  2,
  'RLS is enabled on every open play table'
);

-- ---------------------------------------------------------------------------
-- Hosting, as user A
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select lives_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('badminton', 'Sunday doubles', now() + interval '1 day', 'GOR Sudirman', 3) $$,
  'a user can host an open play'
);

select is(
  (select host_id from public.open_plays where title = 'Sunday doubles'),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
  'the host defaults to the signed-in user'
);

select is(
  (select array_agg(profile_id) from public.open_play_participants
    where open_play_id = pg_temp.game_id('Sunday doubles')),
  array['aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa']::uuid[],
  'the host takes the first slot'
);

select throws_ok(
  $$ insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
     values ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'badminton', 'Fake', now() + interval '1 day', 'GOR', 4) $$,
  '42501', null, 'a user cannot host as someone else'
);

select throws_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('badminton', 'Alone', now() + interval '1 day', 'GOR', 1) $$,
  '23514', null, 'an open play needs room for at least 2 players'
);

select throws_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('badminton', 'Crowd', now() + interval '1 day', 'GOR', 101) $$,
  '23514', null, 'an open play holds at most 100 players'
);

select throws_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('badminton', 'Yesterday', now() - interval '1 hour', 'GOR', 4) $$,
  '42501', null, 'an open play cannot be created in the past'
);

select throws_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('badminton', '  ', now() + interval '1 day', 'GOR', 4) $$,
  '23514', null, 'a title cannot be blank'
);

select throws_ok(
  $$ update public.open_plays set max_players = 100 where title = 'Sunday doubles' $$,
  '42501', null, 'clients cannot change capacity after creation'
);

select throws_ok(
  $$ delete from public.open_plays where title = 'Sunday doubles' $$,
  '42501', null, 'clients cannot delete an open play'
);

select lives_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('running', 'Morning run', now() + interval '2 days', 'GBK', 5) $$,
  'a second open play can be hosted'
);

-- A retired sport can no longer be hosted.
reset role;
update public.sports set is_active = false where slug = 'golf';
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select throws_ok(
  $$ insert into public.open_plays (sport_slug, title, starts_at, venue_name, max_players)
     values ('golf', 'Retired', now() + interval '1 day', 'GOR', 4) $$,
  '42501', null, 'a retired sport cannot be hosted'
);

-- ---------------------------------------------------------------------------
-- Joining: B joins twice, C fills the last slot
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is((select count(*)::int from public.open_plays), 2, 'signed-in users can read all open plays');

select lives_ok(
  $$ select public.join_open_play(pg_temp.game_id('Sunday doubles')) $$,
  'a user can join an open play with room'
);

select is(pg_temp.players('Sunday doubles'), 2, 'joining adds one participant');

select lives_ok(
  $$ select public.join_open_play(pg_temp.game_id('Sunday doubles')) $$,
  'joining twice is not an error (a retried request is safe)'
);

select is(pg_temp.players('Sunday doubles'), 2, 'joining twice adds no second participant');

select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');

select lives_ok(
  $$ select public.join_open_play(pg_temp.game_id('Sunday doubles')) $$,
  'a user can take the last slot'
);

-- ---------------------------------------------------------------------------
-- Full game, as user D
-- ---------------------------------------------------------------------------

select pg_temp.act_as('dddddddd-dddd-dddd-dddd-dddddddddddd');

select throws_ok(
  $$ select public.join_open_play(pg_temp.game_id('Sunday doubles')) $$,
  'OP001', null, 'joining a full open play is refused'
);

select throws_ok(
  $$ insert into public.open_play_participants (open_play_id, profile_id)
     values (pg_temp.game_id('Sunday doubles'), 'dddddddd-dddd-dddd-dddd-dddddddddddd') $$,
  '42501', null, 'clients cannot skip join_open_play() by inserting a participant'
);

select is(pg_temp.players('Sunday doubles'), 3, 'a full open play stays at max_players');

-- A member of a full game is not told it is full.
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select lives_ok(
  $$ select public.join_open_play(pg_temp.game_id('Sunday doubles')) $$,
  'a member re-joining a full open play is not an error'
);

-- ---------------------------------------------------------------------------
-- Other refusals
-- ---------------------------------------------------------------------------

-- E has no profile yet.
select pg_temp.act_as('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee');

select throws_ok(
  $$ select public.join_open_play(pg_temp.game_id('Morning run')) $$,
  '23503', null, 'a user without a profile cannot join'
);

select throws_ok(
  $$ select public.join_open_play('00000000-0000-0000-0000-000000000000') $$,
  'OP003', null, 'joining an open play that does not exist is refused'
);

-- A game that has already started (only possible to create outside the API).
reset role;
insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'badminton', 'Already started', now() - interval '1 hour', 'GOR', 4);
select pg_temp.act_as('dddddddd-dddd-dddd-dddd-dddddddddddd');

select throws_ok(
  $$ select public.join_open_play(pg_temp.game_id('Already started')) $$,
  'OP002', null, 'joining an open play that already started is refused'
);

-- ---------------------------------------------------------------------------
-- Anonymous (signed-out) access
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();

select throws_ok(
  $$ select public.join_open_play(pg_temp.game_id('Morning run')) $$,
  '42501', null, 'signed-out users cannot join'
);

select throws_ok(
  $$ select * from public.open_plays $$,
  '42501', null, 'signed-out users cannot read open plays'
);

-- ---------------------------------------------------------------------------
-- Account deletion
-- ---------------------------------------------------------------------------

reset role;
delete from auth.users where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

select is(
  (select count(*)::int from public.open_plays)
  + (select count(*)::int from public.open_play_participants),
  0,
  'deleting the host removes their open plays and every participant row'
);

select * from finish();
rollback;
