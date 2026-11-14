-- Synthetic people for local development, so the swipe deck has someone in it.
--
--   psql "postgresql://postgres:postgres@127.0.0.1:54322/postgres" -f supabase/dev-seed.sql
--
-- Why this is not seed.sql: the CLI runs seed.sql on every `supabase db reset`,
-- and the database tests expect to start from nothing. This file is run by hand,
-- for development only. All names and bios are made up.
--
-- Safe to run again: it replaces its own rows (ids that start with d0000000) and
-- touches nothing else. Run it again after creating a new local account, so the
-- new account also gets a few likes from these people.
--
-- The twelve people cannot sign in (no password); they only exist to be swiped on. One more account can:
-- demo@sportify.test with the password sportify123 (a made-up local login, worth nothing anywhere else).

begin;

delete from auth.users where id::text like 'd0000000-%';

create temp table persona (n int, username text, display_name text, bio text, goals public.play_goal[]) on commit drop;
insert into persona values
  (1,  'dev_rani',   'Rani',   'Weekend shuttle fan, always up for doubles.',  '{meet_new_people,stay_active}'),
  (2,  'dev_dimas',  'Dimas',  'Five-a-side on Thursday nights.',              '{just_for_fun,join_games_instantly}'),
  (3,  'dev_sari',   'Sari',   'Slow morning runs and yoga.',                  '{stay_active,get_fitter}'),
  (4,  'dev_bayu',   'Bayu',   'Training for a club tournament.',              '{train_seriously,find_practice_partner}'),
  (5,  'dev_putri',  'Putri',  'New to padel, learning fast.',                 '{meet_new_people,just_for_fun}'),
  (6,  'dev_agus',   'Agus',   'Long rides on Sunday, any pace.',              '{get_fitter,host_games}'),
  (7,  'dev_nadia',  'Nadia',  'Lap swimming before work.',                    '{stay_active}'),
  (8,  'dev_fajar',  'Fajar',  NULL,                                           '{train_seriously}'),
  (9,  'dev_lina',   'Lina',   'Just started badminton, looking for patient partners.', '{meet_new_people,just_for_fun}'),
  (10, 'dev_eko',    'Eko',    'Gym regular, happy to spot and run.',          '{get_fitter,find_practice_partner}'),
  (11, 'dev_maya',   'Maya',   'Racket sports and the occasional ride.',       '{host_games,discover_courts}'),
  (12, 'dev_rizky',  'Rizky',  'Pickup basketball when the court is free.',    '{join_games_instantly,meet_new_people}');

insert into auth.users (id, email)
select ('d0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, username || '@sportify.test' from persona;

insert into public.profiles (id, username, display_name, bio, goals)
select ('d0000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid, username, display_name, bio, goals from persona;

-- The demo account, so a fresh checkout has a login. It is a full account: confirmed email, a profile, sports.
insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, recovery_token, email_change_token_new, email_change
) values (
  '00000000-0000-0000-0000-000000000000', 'd0000000-0000-0000-0000-00000000d3d0', 'authenticated', 'authenticated',
  'demo@sportify.test', extensions.crypt('sportify123', extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}', '{}', now(), now(),
  '', '', '', ''
);

insert into auth.identities (id, user_id, provider_id, provider, identity_data, last_sign_in_at, created_at, updated_at)
values (
  gen_random_uuid(), 'd0000000-0000-0000-0000-00000000d3d0', 'd0000000-0000-0000-0000-00000000d3d0', 'email',
  '{"sub":"d0000000-0000-0000-0000-00000000d3d0","email":"demo@sportify.test","email_verified":true}',
  now(), now(), now()
);

insert into public.profiles (id, username, display_name, bio, goals)
values (
  'd0000000-0000-0000-0000-00000000d3d0', 'demo', 'Budi Santoso',
  'Competitive player. Badminton and basketball fan. Jakarta based.',
  '{get_fitter,host_games,meet_new_people}'
);

insert into public.profile_sports (profile_id, sport_slug, skill_level) values
  ('d0000000-0000-0000-0000-00000000d3d0', 'badminton', 'advanced'),
  ('d0000000-0000-0000-0000-00000000d3d0', 'basketball', 'intermediate'),
  ('d0000000-0000-0000-0000-00000000d3d0', 'running', 'beginner');

insert into public.profile_sports (profile_id, sport_slug, skill_level)
select ('d0000000-0000-0000-0000-' || lpad(s.n::text, 12, '0'))::uuid, s.sport, s.level::public.skill_level
from (values
  (1, 'badminton', 'intermediate'), (1, 'running', 'beginner'),
  (2, 'football', 'intermediate'),  (2, 'basketball', 'beginner'),
  (3, 'yoga_pilates', 'beginner'),  (3, 'running', 'intermediate'),
  (4, 'badminton', 'advanced'),     (4, 'table_tennis', 'intermediate'),
  (5, 'tennis', 'intermediate'),    (5, 'padel', 'beginner'),
  (6, 'cycling', 'advanced'),       (6, 'running', 'advanced'),
  (7, 'swimming', 'intermediate'),  (7, 'gym', 'beginner'),
  (8, 'football', 'advanced'),
  (9, 'badminton', 'beginner'),     (9, 'yoga_pilates', 'beginner'),
  (10, 'gym', 'advanced'),          (10, 'running', 'intermediate'),
  (11, 'padel', 'intermediate'),    (11, 'tennis', 'beginner'), (11, 'cycling', 'beginner'),
  (12, 'basketball', 'intermediate'), (12, 'football', 'beginner')
) as s(n, sport, level);

-- Rani, Bayu, Lina and Rizky have already liked every real account (and the demo one), so swiping
-- right on any of them shows the match screen straight away.
insert into public.swipes (user_low, user_high, low_choice, high_choice)
select least(d.id, r.id), greatest(d.id, r.id),
       case when d.id < r.id then 'like'::public.swipe_choice end,
       case when d.id > r.id then 'like'::public.swipe_choice end
from public.profiles d
cross join public.profiles r
where d.username in ('dev_rani', 'dev_bayu', 'dev_lina', 'dev_rizky')
  and (r.id::text not like 'd0000000-%' or r.username = 'demo')
on conflict do nothing;

-- A few games to join. Hosted by the synthetic people, so a real account can join them.
-- The host takes the first slot (a trigger); 'Tournament practice' is already full.
insert into public.open_plays (host_id, sport_slug, title, starts_at, venue_name, max_players)
select p.id, g.sport, g.title, date_trunc('hour', now()) + g.starts_in, g.venue, g.max
from (values
  ('dev_rani',  'badminton', 'Evening doubles',     interval '2 days 3 hours',  'GOR Senayan',      4),
  ('dev_dimas', 'football',  'Five-a-side night', interval '3 days 5 hours',  'Futsal Kemang',    10),
  ('dev_sari',  'running',   'Easy morning run',     interval '1 day 18 hours',  'GBK track',        6),
  ('dev_bayu',  'badminton', 'Tournament practice',  interval '1 day 6 hours',   'GOR Kelapa Gading', 2)
) as g(username, sport, title, starts_in, venue, max)
join public.profiles p on p.username = g.username;

insert into public.open_play_participants (open_play_id, profile_id)
select o.id, p.id
from public.open_plays o, public.profiles p
where o.title = 'Tournament practice' and p.username = 'dev_lina';

commit;

select count(*) || ' synthetic people, ' ||
       (select count(*) from public.profiles where id::text not like 'd0000000-%' or username = 'demo') || ' account(s) liked by 4 of them' as seeded
from public.profiles where id::text like 'd0000000-%';
