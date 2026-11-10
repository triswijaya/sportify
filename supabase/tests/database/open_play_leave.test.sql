-- leave_open_play(): the way out of a game.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(11);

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

-- A is the host of a 2-player game ("Duo") and a 4-player game ("Quad").
-- "Started" is in the past, which the insert policy would refuse, so it is made
-- as the table owner.
insert into public.open_plays (id, host_id, sport_slug, title, starts_at, venue_name, max_players)
select v.id, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', (select slug from public.sports where is_active limit 1),
       v.title, now() + v.delta, 'Court', v.max
from (values
  ('10000000-0000-0000-0000-000000000001'::uuid, 'Duo',     interval '1 day',   2),
  ('10000000-0000-0000-0000-000000000002'::uuid, 'Quad',    interval '2 days',  4),
  ('10000000-0000-0000-0000-000000000003'::uuid, 'Started', interval '-1 hour', 4)
) as v(id, title, delta, max);

-- B is in Duo (full) and Quad, and in Started; C is in Quad.
insert into public.open_play_participants (open_play_id, profile_id) values
  ('10000000-0000-0000-0000-000000000001', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  ('10000000-0000-0000-0000-000000000002', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  ('10000000-0000-0000-0000-000000000002', 'cccccccc-cccc-cccc-cccc-cccccccccccc'),
  ('10000000-0000-0000-0000-000000000003', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

create function pg_temp.members(g uuid) returns text[]
language sql as $$
  select coalesce(array_agg(p.username order by p.username), '{}')
  from public.open_play_participants o join public.profiles p on p.id = o.profile_id
  where o.open_play_id = g
$$;
grant execute on function pg_temp.members(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- As B
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select lives_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000002') $$,
  'a player can leave a game'
);

select is(
  pg_temp.members('10000000-0000-0000-0000-000000000002'),
  array['user_a', 'user_c'],
  'only the person who left is removed'
);

select lives_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000002') $$,
  'leaving twice changes nothing and is not an error, so a retried request is safe'
);

select throws_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000099') $$,
  'OP003', null, 'leaving a game that does not exist is OP003'
);

select throws_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000003') $$,
  'OP002', null, 'a game that has started cannot be left'
);

-- The slot B gave up in the full game is free for someone else.
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select public.leave_open_play('10000000-0000-0000-0000-000000000001');
select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');
select lives_ok(
  $$ select public.join_open_play('10000000-0000-0000-0000-000000000001') $$,
  'a slot freed by leaving can be taken'
);

select is(
  pg_temp.members('10000000-0000-0000-0000-000000000001'),
  array['user_a', 'user_c'],
  'the game is full again with the new player'
);

-- B left the game above, so B is not in it. Calling it again must not touch C.
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select lives_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000001') $$,
  'leaving a game I am not in is not an error'
);

select is(
  pg_temp.members('10000000-0000-0000-0000-000000000001'),
  array['user_a', 'user_c'],
  'and it removes nobody else'
);

-- ---------------------------------------------------------------------------
-- The host and signed-out callers
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select throws_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000002') $$,
  'OP004', null, 'the host cannot leave their own game'
);

select pg_temp.act_as_anon();
select throws_ok(
  $$ select public.leave_open_play('10000000-0000-0000-0000-000000000002') $$,
  '42501', null, 'signed-out callers cannot call it'
);

select * from finish();
rollback;
