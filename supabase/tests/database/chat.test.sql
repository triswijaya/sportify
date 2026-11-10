-- Chat: messages between two people who matched, sent safely and read privately.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(26);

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

-- A and B matched. A liked C but C has not answered. D never swiped with anyone.
-- E matched A a day ago and they have not written yet. U matched nobody.
insert into auth.users (id, email) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'a@sportify.test'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'b@sportify.test'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'c@sportify.test'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'd@sportify.test'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'e@sportify.test');

insert into public.profiles (id, username, display_name, goals) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'user_a', 'A', '{just_for_fun}'),
  ('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'user_b', 'B', '{just_for_fun}'),
  ('cccccccc-cccc-cccc-cccc-cccccccccccc', 'user_c', 'C', '{just_for_fun}'),
  ('dddddddd-dddd-dddd-dddd-dddddddddddd', 'user_d', 'D', '{just_for_fun}'),
  ('eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'user_e', 'E', '{just_for_fun}');

insert into public.swipes (user_low, user_high, low_choice, high_choice, matched_at) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'like', 'like', now()),
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'eeeeeeee-eeee-eeee-eeee-eeeeeeeeeeee', 'like', 'like', now() - interval '1 day');
insert into public.swipes (user_low, user_high, low_choice) values
  ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'cccccccc-cccc-cccc-cccc-cccccccccccc', 'like');

-- ---------------------------------------------------------------------------
-- Sending, as A
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select is(
  (select body from public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Hello B', '11111111-1111-1111-1111-111111111111')),
  'Hello B',
  'two people who matched can message each other'
);

select is(
  (select sender_id from public.messages where client_id = '11111111-1111-1111-1111-111111111111'),
  'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa'::uuid,
  'the sender is always the signed-in user'
);

select is(
  (select body from public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '   spaced   ', '22222222-2222-2222-2222-222222222222')),
  'spaced',
  'surrounding spaces are trimmed'
);

select is(
  (select id from public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'Hello B', '11111111-1111-1111-1111-111111111111')),
  (select id from public.messages where client_id = '11111111-1111-1111-1111-111111111111'),
  'sending the same message again returns the original (a retry is safe)'
);

select is(
  (select count(*)::int from public.messages where client_id = '11111111-1111-1111-1111-111111111111'),
  1,
  'a retried send does not create a second message'
);

select is(
  (select body from public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'a different text', '11111111-1111-1111-1111-111111111111')),
  'Hello B',
  'the first send wins: a retry cannot change what was sent'
);

do $$ begin perform public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'third', '33333333-3333-3333-3333-333333333333'); end $$;

select is(
  (select array_agg(body order by seq) from public.messages),
  array['Hello B', 'spaced', 'third'],
  'messages keep the order they were sent in'
);

-- ---------------------------------------------------------------------------
-- Who may be messaged, and what may be sent
-- ---------------------------------------------------------------------------

select throws_ok(
  $$ select public.send_message('cccccccc-cccc-cccc-cccc-cccccccccccc', 'hi', gen_random_uuid()) $$,
  'CH001', null, 'someone who has not matched back cannot be messaged'
);

select throws_ok(
  $$ select public.send_message('dddddddd-dddd-dddd-dddd-dddddddddddd', 'hi', gen_random_uuid()) $$,
  'CH001', null, 'someone you never swiped with cannot be messaged'
);

select throws_ok(
  $$ select public.send_message('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'hi', gen_random_uuid()) $$,
  'CH001', null, 'you cannot message yourself'
);

select throws_ok(
  $$ select public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '   ', gen_random_uuid()) $$,
  '23514', null, 'an empty message is refused'
);

select throws_ok(
  $$ select public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', repeat('x', 2001), gen_random_uuid()) $$,
  '23514', null, 'a message over 2,000 characters is refused'
);

-- ---------------------------------------------------------------------------
-- Reading, as B and as an outsider
-- ---------------------------------------------------------------------------

select pg_temp.act_as('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb');

select is((select count(*)::int from public.messages), 3, 'the other person in the match can read the conversation');

select is(
  (select sender_id from public.send_message('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'Hi A', '11111111-1111-1111-1111-111111111111')),
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
  'a client id only has to be unique per sender, so B can reuse A''s'
);

select pg_temp.act_as('cccccccc-cccc-cccc-cccc-cccccccccccc');

select is((select count(*)::int from public.messages), 0, 'someone outside the match cannot read it');

-- ---------------------------------------------------------------------------
-- Messages are written only through send_message()
-- ---------------------------------------------------------------------------

select pg_temp.act_as('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa');

select throws_ok(
  $$ insert into public.messages (user_low, user_high, sender_id, body, client_id)
     values ('aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb',
             'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'sneaky', gen_random_uuid()) $$,
  '42501', null, 'clients cannot insert a message directly'
);

select throws_ok(
  $$ update public.messages set body = 'edited' $$,
  '42501', null, 'messages cannot be edited'
);

select throws_ok(
  $$ delete from public.messages $$,
  '42501', null, 'messages cannot be deleted by clients'
);

-- The app calls this function by argument name over the API. The same names are
-- pinned on the Dart side in app/test/features/chat/chat_repository_test.dart.
select is(
  (select proargnames from pg_proc where proname = 'send_message' and pronamespace = 'public'::regnamespace),
  array['p_to', 'p_body', 'p_client_id'],
  'send_message declares the argument names the app sends'
);

-- ---------------------------------------------------------------------------
-- The conversation list
-- ---------------------------------------------------------------------------

select is(
  (select array_agg(username order by last_at desc nulls last, username) from public.my_conversations()),
  array['user_b', 'user_e'],
  'the list holds matches only, the one with the latest activity first'
);

select is(
  (select last_body from public.my_conversations() where username = 'user_b'),
  'Hi A',
  'each conversation shows its latest message'
);

select is(
  (select last_sender from public.my_conversations() where username = 'user_b'),
  'bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb'::uuid,
  'and who sent it'
);

select is(
  (select last_body from public.my_conversations() where username = 'user_e'),
  null,
  'a match nobody has written in yet shows no message'
);

-- ---------------------------------------------------------------------------
-- Signed out, realtime, and account deletion
-- ---------------------------------------------------------------------------

select pg_temp.act_as_anon();

select throws_ok(
  $$ select public.send_message('bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'hi', gen_random_uuid()) $$,
  '42501', null, 'signed-out users cannot send'
);

reset role;

select is(
  (select count(*)::int from pg_publication_tables
    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'messages'),
  1,
  'new messages are published to realtime subscribers'
);

delete from auth.users where id = 'aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa';

select is(
  (select count(*)::int from public.messages),
  0,
  'deleting an account removes the conversations it was part of'
);

select * from finish();
rollback;
