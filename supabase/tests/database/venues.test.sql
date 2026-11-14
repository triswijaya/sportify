-- Venues: readable by signed-in users, writable by nobody through the API, and only sensible rows allowed.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(12);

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

insert into auth.users (id, email) values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test');
insert into public.profiles (id, username, display_name) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_a', 'A');

-- ---------------------------------------------------------------------------
-- As a signed-in user
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select is((select count(*)::int from public.venues), 3, 'a signed-in user sees the three venues');

select is(
  (select name from public.venues order by sort_order limit 1),
  'Harborfield Sports Complex',
  'they come in the order they are meant to be shown'
);

select is(
  (select rating from public.venues where slug = 'harborfield'),
  4.8,
  'a venue carries its rating'
);

select throws_ok(
  $$ insert into public.venues (slug, name, address, city, area, description, opens_at, closes_at, rating)
     values ('mine', 'Mine', 'x', 'x', 'x', 'x', '08:00', '20:00', 4) $$,
  '42501', null, 'a signed-in user cannot add a venue'
);

select throws_ok(
  $$ update public.venues set rating = 5 where slug = 'harborfield' $$,
  '42501', null, 'cannot change a venue'
);

select throws_ok(
  $$ delete from public.venues where slug = 'harborfield' $$,
  '42501', null, 'cannot remove a venue'
);

-- ---------------------------------------------------------------------------
-- Not signed in
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();

select throws_ok(
  $$ select * from public.venues $$,
  '42501', null, 'someone not signed in cannot read venues'
);

-- ---------------------------------------------------------------------------
-- What a row may hold (checked as the owner of the table, which skips privileges but not constraints)
-- ---------------------------------------------------------------------------

reset role;

create function pg_temp.venue(p_slug text, p_rating numeric, p_opens time, p_closes time, p_amenities text[])
returns void language sql as $$
  insert into public.venues (slug, name, address, city, area, description, opens_at, closes_at, rating, amenities)
  values (p_slug, 'V', 'a', 'c', 'z', 'd', p_opens, p_closes, p_rating, p_amenities);
$$;

select lives_ok(
  $$ select pg_temp.venue('ok-venue', 4.2, '08:00', '20:00', '{fields,wifi}') $$,
  'a sensible venue is accepted'
);

select throws_ok(
  $$ select pg_temp.venue('too-good', 5.5, '08:00', '20:00', '{}') $$,
  '23514', null, 'a rating above 5 is refused'
);

select throws_ok(
  $$ select pg_temp.venue('closed', 4, '20:00', '08:00', '{}') $$,
  '23514', null, 'a venue cannot close before it opens'
);

select throws_ok(
  $$ select pg_temp.venue('pool-party', 4, '08:00', '20:00', '{jacuzzi}') $$,
  '23514', null, 'an amenity that is not in the list is refused'
);

select throws_ok(
  $$ select pg_temp.venue('Bad Slug', 4, '08:00', '20:00', '{}') $$,
  '23514', null, 'a slug has to be lowercase words joined by dashes'
);

select * from finish();
rollback;
