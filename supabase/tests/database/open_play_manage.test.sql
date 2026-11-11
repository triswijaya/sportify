-- update_open_play() and cancel_open_play(): what a host can do with their own game.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(17);

delete from auth.users;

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

insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'c@sportify.test');

insert into public.profiles (id, username, display_name) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_a', 'Host A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'user_b', 'B'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'user_c', 'C');

-- A hosts all three. "Started" is in the past, which the insert policy would refuse, so the games
-- are made as the table owner. B and C are in Quad and Cancelme.
insert into public.open_plays (id, host_id, sport_slug, title, starts_at, venue_name, max_players)
select v.id, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', (select slug from public.sports where is_active limit 1),
       v.title, now() + v.delta, 'Court', v.max
from (values
  ('10000000-0000-0000-0000-000000000001'::uuid, 'Quad',      interval '2 days',  4),
  ('10000000-0000-0000-0000-000000000002'::uuid, 'Started',   interval '-1 hour', 4),
  ('10000000-0000-0000-0000-000000000003'::uuid, 'Cancelme',  interval '3 days',  4)
) as v(id, title, delta, max);

insert into public.open_play_participants (open_play_id, profile_id) values
  ('10000000-0000-0000-0000-000000000001', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  ('10000000-0000-0000-0000-000000000001', 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  ('10000000-0000-0000-0000-000000000003', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

create function pg_temp.members(g uuid) returns text[]
language sql as $$
  select coalesce(array_agg(p.username order by p.username), '{}')
  from public.open_play_participants o join public.profiles p on p.id = o.profile_id
  where o.open_play_id = g
$$;
grant execute on function pg_temp.members(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Editing, as the host (A)
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select lives_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'Doubles night', now() + interval '5 days', 'GOR Senayan', 6) $$,
  'the host can change the details of their game'
);

select is(
  (select title || '|' || venue_name || '|' || max_players from public.open_plays where id = '10000000-0000-0000-0000-000000000001'),
  'Doubles night|GOR Senayan|6',
  'the new title, venue and capacity are stored'
);

select ok(
  (select starts_at > now() + interval '4 days' from public.open_plays where id = '10000000-0000-0000-0000-000000000001'),
  'the new start time is stored'
);

select is(
  pg_temp.members('10000000-0000-0000-0000-000000000001'),
  array['user_a', 'user_b', 'user_c'],
  'editing does not touch who is in the game'
);

select lives_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'Doubles night', now() + interval '5 days', 'GOR Senayan', 3) $$,
  'capacity can be lowered down to the number of players already in'
);

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'Doubles night', now() + interval '5 days', 'GOR Senayan', 2) $$,
  'OP006', null, 'capacity cannot go below the players already in (OP006)'
);

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'Doubles night', now() - interval '1 hour', 'GOR Senayan', 4) $$,
  'OP007', null, 'the new start time must be in the future (OP007)'
);

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', '   ', now() + interval '5 days', 'GOR Senayan', 4) $$,
  '23514', null, 'the same rules as when creating apply: a title cannot be blank'
);

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000099', 'x', now() + interval '1 day', 'Court', 4) $$,
  'OP003', null, 'a game that does not exist is OP003'
);

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000002', 'x', now() + interval '1 day', 'Court', 4) $$,
  'OP002', null, 'a game that has started cannot be edited (OP002)'
);

-- ---------------------------------------------------------------------------
-- Not the host
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'Hijacked', now() + interval '1 day', 'Elsewhere', 4) $$,
  'OP005', null, 'a player who is not the host cannot edit the game (OP005)'
);

select throws_ok(
  $$ select public.cancel_open_play('10000000-0000-0000-0000-000000000003') $$,
  'OP005', null, 'a player who is not the host cannot cancel it (OP005)'
);

-- ---------------------------------------------------------------------------
-- Cancelling, as the host
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select throws_ok(
  $$ select public.cancel_open_play('10000000-0000-0000-0000-000000000002') $$,
  'OP002', null, 'a game that has started cannot be cancelled (OP002)'
);

select lives_ok(
  $$ select public.cancel_open_play('10000000-0000-0000-0000-000000000003') $$,
  'the host can cancel their game'
);

select is(
  (select count(*)::int from public.open_plays where id = '10000000-0000-0000-0000-000000000003')
  + (select count(*)::int from public.open_play_participants where open_play_id = '10000000-0000-0000-0000-000000000003'),
  0,
  'the game and its players are gone'
);

select throws_ok(
  $$ select public.cancel_open_play('10000000-0000-0000-0000-000000000003') $$,
  'OP003', null, 'cancelling it again is OP003, not a silent success'
);

-- ---------------------------------------------------------------------------
-- Signed out
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();

select throws_ok(
  $$ select public.update_open_play('10000000-0000-0000-0000-000000000001', 'x', now() + interval '1 day', 'Court', 4) $$,
  '42501', null, 'signed-out callers cannot edit or cancel'
);

select * from finish();
rollback;
