-- open_plays_upcoming(): what the Open Play tab shows.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(18);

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

-- Games are made as the table owner so one of them can start in the past, which
-- the insert policy would refuse. Joining goes through the real function.
create temp table sport as
  select (array_agg(slug order by sort_order))[1] as one, (array_agg(slug order by sort_order))[2] as two
  from public.sports where is_active;
grant select on sport to authenticated;

insert into public.open_plays (id, host_id, sport_slug, title, starts_at, venue_name, max_players)
select v.id, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', v.slug, v.title, now() + v.delta, 'Court', v.max
from sport, lateral (values
  ('10000000-0000-0000-0000-000000000001'::uuid, sport.one, 'Later',   interval '3 days',  4),
  ('10000000-0000-0000-0000-000000000002'::uuid, sport.one, 'Sooner',  interval '1 day',   2),
  ('10000000-0000-0000-0000-000000000003'::uuid, sport.two, 'Other',   interval '2 days',  6),
  ('10000000-0000-0000-0000-000000000004'::uuid, sport.one, 'Started', interval '-1 hour', 4)
) as v(id, slug, title, delta, max);

-- B joins "Sooner", which is then full (host + B = 2).
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select public.join_open_play('10000000-0000-0000-0000-000000000002');

-- ---------------------------------------------------------------------------
-- As B
-- ---------------------------------------------------------------------------

select is(
  (select array_agg(title order by starts_at) from public.open_plays_upcoming()),
  array['Sooner', 'Other', 'Later'],
  'lists games that have not started, soonest first'
);

select is(
  (select players from public.open_plays_upcoming() where title = 'Sooner'),
  2,
  'the player count includes the host'
);

select is(
  (select players from public.open_plays_upcoming() where title = 'Later'),
  1,
  'a game nobody has joined has only its host'
);

select is(
  (select joined from public.open_plays_upcoming() where title = 'Sooner'),
  true,
  'joined is true for a game the caller is in'
);

select is(
  (select joined from public.open_plays_upcoming() where title = 'Later'),
  false,
  'joined is false for a game the caller is not in'
);

select is(
  (select host_name from public.open_plays_upcoming() where title = 'Later'),
  'Host A',
  'the host is shown by display name'
);

select ok(
  exists (select 1 from public.open_plays_upcoming() where title = 'Sooner' and players = max_players),
  'a full game is still listed, so the app can show it as full'
);

select is(
  (select array_agg(title order by starts_at) from public.open_plays_upcoming((select one from sport))),
  array['Sooner', 'Later'],
  'a sport filter keeps only that sport'
);

select is(
  (select sport_name is not null from public.open_plays_upcoming() where title = 'Other'),
  true,
  'each game carries its sport name'
);

-- ---------------------------------------------------------------------------
-- As the host, and signed out
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select is(
  (select joined from public.open_plays_upcoming() where title = 'Later'),
  true,
  'the host counts as joined in their own game'
);

select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');
select is(
  (select joined from public.open_plays_upcoming() where title = 'Sooner'),
  false,
  'joined is about the caller: C is not in the game B joined'
);

-- ---------------------------------------------------------------------------
-- "My games": the filter is applied before the limit of 50
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is(
  (select array_agg(title order by starts_at) from public.open_plays_upcoming(p_mine => true)),
  array['Sooner'],
  'mine keeps only the games the caller is in'
);

select is(
  (select array_agg(title order by starts_at) from public.open_plays_upcoming((select two from sport), true)),
  null::text[],
  'mine and a sport filter combine: B is in no game of that sport'
);

select is(
  (select count(*)::int from public.open_plays_upcoming(p_mine => false)),
  3,
  'mine = false is the same as not asking'
);

-- 55 games that start sooner than anything above, hosted by A. B joins one that starts after all of them.
reset role;
insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
select 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', (select one from sport), 'Crowd ' || n, now() + interval '1 hour' + n * interval '1 minute', 'Court', 4
from generate_series(1, 55) as n;
insert into public.open_plays (id, host_id, sport_slug, title, starts_at, venue_name, max_players)
values ('10000000-0000-0000-0000-000000000099', 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', (select one from sport),
        'Far away', now() + interval '60 days', 'Court', 4);
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select public.join_open_play('10000000-0000-0000-0000-000000000099');

select is(
  (select count(*)::int from public.open_plays_upcoming() where title = 'Far away'),
  0,
  'the plain list stops at 50, so a game beyond them is not in it'
);

select is(
  (select array_agg(title order by starts_at) from public.open_plays_upcoming(p_mine => true)),
  array['Sooner', 'Far away'],
  'mine still finds a game of the caller that is beyond the 50th'
);

select is(
  (select count(*)::int from public.open_plays_upcoming(p_mine => true) where not joined),
  0,
  'every game that mine returns is one the caller is in'
);

select pg_temp.act_as_anon();
select throws_ok(
  $$ select * from public.open_plays_upcoming() $$,
  '42501', null, 'signed-out users cannot list open plays'
);

select * from finish();
rollback;
