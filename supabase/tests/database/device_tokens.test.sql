-- Device tokens: where push notifications for a person are sent.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(14);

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
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test');

insert into public.profiles (id, username, display_name) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_a', 'A'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'user_b', 'B');

-- A real token is about 150 characters; these only need to pass the length check.
create function pg_temp.token(n int) returns text
language sql immutable as $$ select 'fcm-token-' || lpad(n::text, 30, '0') $$;

-- ---------------------------------------------------------------------------
-- As A
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select lives_ok(
  $$ select public.register_device_token(pg_temp.token(1), 'android') $$,
  'a signed-in user can register a device'
);

select is(
  (select count(*)::int from public.device_tokens where token = pg_temp.token(1) and user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  1,
  'the token is stored for the caller'
);

select public.register_device_token(pg_temp.token(1), 'android');
select is(
  (select count(*)::int from public.device_tokens where token = pg_temp.token(1)),
  1,
  'registering the same token again keeps one row, so the app can do it on every start'
);

select throws_ok(
  $$ select public.register_device_token(pg_temp.token(2), 'symbian') $$,
  '23514', null, 'only android and ios are known platforms'
);

select throws_ok(
  $$ select public.register_device_token('short', 'android') $$,
  '23514', null, 'a token that cannot be real is refused'
);

select throws_ok(
  $$ insert into public.device_tokens (token, user_id, platform)
     values (pg_temp.token(3), 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'android') $$,
  '42501', null, 'clients cannot write tokens directly'
);

-- A keeps at most 10 devices: the newest stay.
select public.register_device_token(pg_temp.token(n), 'android') from generate_series(10, 21) as n;
select is(
  (select count(*)::int from public.device_tokens where user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  10,
  'a person keeps at most 10 devices, so the table cannot grow without limit'
);
select ok(
  exists (select 1 from public.device_tokens where token = pg_temp.token(21)),
  'and the newest one is kept'
);

-- ---------------------------------------------------------------------------
-- The same phone, a different account
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select public.register_device_token(pg_temp.token(21), 'android');
select is(
  (select user_id from public.device_tokens where token = pg_temp.token(21)),
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
  'a device signed in by someone else moves to them, so A stops getting B''s notifications'
);

select is(
  (select count(*)::int from public.device_tokens where user_id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'),
  0,
  'a person reads only their own tokens'
);

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select public.unregister_device_token(pg_temp.token(21));
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select is(
  (select count(*)::int from public.device_tokens where token = pg_temp.token(21)),
  1,
  'unregistering a token that is not mine changes nothing'
);

select public.unregister_device_token(pg_temp.token(21));
select is(
  (select count(*)::int from public.device_tokens where token = pg_temp.token(21)),
  0,
  'unregistering my own token removes it (on sign out)'
);

-- ---------------------------------------------------------------------------
-- Signed out, and the table nobody but the server reads
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();
select throws_ok(
  $$ select public.register_device_token(pg_temp.token(30), 'android') $$,
  '42501', null, 'signed-out callers cannot register'
);

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select throws_ok(
  $$ select count(*) from public.push_log $$,
  '42501', null, 'clients cannot read the log of sent notifications'
);

select * from finish();
rollback;
