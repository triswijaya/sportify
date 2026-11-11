-- Game chat: messages between the people in one open play.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(16);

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

-- A hosts two games. B is in "Quad", C is in "Other". Nobody else is in either.
insert into public.open_plays (id, host_id, sport_slug, title, starts_at, venue_name, max_players)
select v.id, 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', (select slug from public.sports where is_active limit 1),
       v.title, now() + interval '2 days', 'Court', 4
from (values
  ('10000000-0000-0000-0000-000000000001'::uuid, 'Quad'),
  ('10000000-0000-0000-0000-000000000002'::uuid, 'Other')
) as v(id, title);

insert into public.open_play_participants (open_play_id, profile_id) values
  ('10000000-0000-0000-0000-000000000001', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'),
  ('10000000-0000-0000-0000-000000000002', 'cccccccc-cccc-cccc-cccc-cccccccccccc');

-- ---------------------------------------------------------------------------
-- Sending, as B (in Quad)
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is(
  (select sender_id from public.send_game_message(
     '10000000-0000-0000-0000-000000000001', 'hello team', '20000000-0000-0000-0000-000000000001')),
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
  'a player can send to their game, and the sender is the caller'
);

select is(
  (select id from public.send_game_message(
     '10000000-0000-0000-0000-000000000001', 'hello team', '20000000-0000-0000-0000-000000000001')),
  (select id from public.game_messages where client_id = '20000000-0000-0000-0000-000000000001'),
  'sending the same client id again returns the first message'
);

select is(
  (select count(*)::int from public.send_game_message(
     '10000000-0000-0000-0000-000000000001', 'changed text', '20000000-0000-0000-0000-000000000001')),
  1,
  'a retry with other text is accepted'
);

select is(
  (select count(*)::int || '|' || min(body) from public.game_messages where client_id = '20000000-0000-0000-0000-000000000001'),
  '1|hello team',
  'a retry stores one message, and the first text wins'
);

select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000001', '   ', gen_random_uuid()) $$,
  '23514', null, 'a blank message is refused'
);

select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000001', repeat('x', 2001), gen_random_uuid()) $$,
  '23514', null, 'a message over 2,000 characters is refused'
);

select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000002', 'let me in', gen_random_uuid()) $$,
  'GC001', null, 'someone who is not in the game cannot send to it'
);

select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000099', 'hello?', gen_random_uuid()) $$,
  'GC001', null, 'a game that does not exist answers the same, so it reveals nothing'
);

select throws_ok(
  $$ insert into public.game_messages (open_play_id, sender_id, body, client_id)
     values ('10000000-0000-0000-0000-000000000001', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'sneaky', gen_random_uuid()) $$,
  '42501', null, 'clients cannot write messages directly'
);

-- ---------------------------------------------------------------------------
-- Reading
-- ---------------------------------------------------------------------------

-- The host is in the game from the start and sees B's message.
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select is(
  (select count(*)::int from public.game_messages where open_play_id = '10000000-0000-0000-0000-000000000001'),
  1,
  'the host reads the messages of their game'
);

-- C is in another game only.
select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');
select is(
  (select count(*)::int from public.game_messages),
  0,
  'someone in another game reads nothing'
);

-- B leaves, and loses the game's chat both ways.
select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');
select public.leave_open_play('10000000-0000-0000-0000-000000000001');
select is(
  (select count(*)::int from public.game_messages),
  0,
  'a player who left can no longer read the chat'
);
select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000001', 'still here?', gen_random_uuid()) $$,
  'GC001', null, 'a player who left can no longer send'
);

-- Order: later messages get a higher seq.
select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select public.send_game_message('10000000-0000-0000-0000-000000000001', 'first', gen_random_uuid());
select public.send_game_message('10000000-0000-0000-0000-000000000001', 'second', gen_random_uuid());
select is(
  (select array_agg(body order by seq) from public.game_messages
    where body in ('first', 'second')),
  array['first', 'second'],
  'messages come back in the order they were stored'
);

-- ---------------------------------------------------------------------------
-- Signed out, and a cancelled game
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();
select throws_ok(
  $$ select public.send_game_message('10000000-0000-0000-0000-000000000001', 'hi', gen_random_uuid()) $$,
  '42501', null, 'signed-out callers cannot send'
);

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');
select public.cancel_open_play('10000000-0000-0000-0000-000000000001');
select set_config('role', 'postgres', true);
select is(
  (select count(*)::int from public.game_messages where open_play_id = '10000000-0000-0000-0000-000000000001'),
  0,
  'cancelling the game removes its chat'
);

select * from finish();
rollback;
