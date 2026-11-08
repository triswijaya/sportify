-- Profiles, the sports catalog, and each user's sports with a skill level.
-- Decisions and trade-offs: docs/adr/0002-profiles-and-sports.md

-- ---------------------------------------------------------------------------
-- Shared helpers
-- ---------------------------------------------------------------------------

-- Keeps updated_at honest no matter which client writes the row. The offline
-- cache uses updated_at to reconcile, so it must never come from the client.
create function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Ordered, so "at your level" can be queried with <, >, and between.
create type public.skill_level as enum ('beginner', 'intermediate', 'advanced', 'pro');

-- ---------------------------------------------------------------------------
-- Sports catalog (reference data, written only by migrations)
-- ---------------------------------------------------------------------------

create table public.sports (
  -- Stable key the app maps to icons and translations. Never rename.
  slug        text primary key check (slug ~ '^[a-z][a-z0-9_]{1,31}$'),
  name        text not null unique check (name = btrim(name) and char_length(name) between 1 and 50),
  sort_order  smallint not null default 0,
  -- Retire a sport without breaking rows that already reference it.
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

comment on table public.sports is 'Sports a user can pick. Reference data: change it only through migrations.';

insert into public.sports (slug, name, sort_order) values
  ('badminton',    'Badminton',    10),
  ('football',     'Football',     20),
  ('running',      'Running',      30),
  ('basketball',   'Basketball',   40),
  ('tennis',       'Tennis',       50),
  ('golf',         'Golf',         60),
  ('table_tennis', 'Table Tennis', 70),
  ('padel',        'Padel',        80),
  ('gym',          'Gym/Fitness',  90),
  ('yoga_pilates', 'Yoga/Pilates', 100),
  ('swimming',     'Swimming',     110),
  ('cycling',      'Cycling',      120);

-- ---------------------------------------------------------------------------
-- Profiles (one per auth user; existing row = onboarding finished)
-- ---------------------------------------------------------------------------

create table public.profiles (
  -- Defaults to the caller, so clients never send (or spoof) an id.
  id            uuid primary key default auth.uid()
                references auth.users (id) on delete cascade,
  -- Lowercase only, so "Tris" and "tris" can never be two accounts.
  username      text not null unique
                check (username ~ '^[a-z0-9_]{3,30}$'),
  display_name  text not null
                check (display_name = btrim(display_name) and char_length(display_name) between 1 and 30),
  -- Null instead of '' or whitespace, so "has a bio" has one meaning.
  bio           text
                check (bio is null or (bio = btrim(bio) and char_length(bio) between 1 and 150)),
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);

comment on table public.profiles is 'Public profile of a user. Holds only data every signed-in user may see.';

create trigger profiles_set_updated_at
  before update on public.profiles
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Sports each user plays, with one skill level per sport
-- ---------------------------------------------------------------------------

create table public.profile_sports (
  profile_id   uuid not null default auth.uid()
               references public.profiles (id) on delete cascade,
  sport_slug   text not null
               references public.sports (slug),
  skill_level  public.skill_level not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  primary key (profile_id, sport_slug)
);

comment on table public.profile_sports is 'Sports a user plays and their skill level in each.';

-- Matching looks up players by sport and level.
create index profile_sports_sport_level_idx on public.profile_sports (sport_slug, skill_level);

create trigger profile_sports_set_updated_at
  before update on public.profile_sports
  for each row execute function public.set_updated_at();

-- ---------------------------------------------------------------------------
-- Privileges: deny by default, then grant only the columns clients may touch.
-- Supabase grants everything on new public tables to anon and authenticated,
-- so take that back first. RLS below then limits which rows.
-- ---------------------------------------------------------------------------

revoke all on table public.sports, public.profiles, public.profile_sports from anon, authenticated;

grant select on table public.sports to authenticated;

grant select on table public.profiles to authenticated;
grant insert (username, display_name, bio) on table public.profiles to authenticated;
grant update (username, display_name, bio) on table public.profiles to authenticated;

grant select, delete on table public.profile_sports to authenticated;
grant insert (sport_slug, skill_level) on table public.profile_sports to authenticated;
grant update (skill_level) on table public.profile_sports to authenticated;

-- Trigger-only function: nobody should call it over the API.
revoke execute on function public.set_updated_at() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- auth.uid() is wrapped in a select so Postgres evaluates it once per query,
-- not once per row.
-- ---------------------------------------------------------------------------

alter table public.sports enable row level security;
alter table public.profiles enable row level security;
alter table public.profile_sports enable row level security;

create policy "Signed-in users can read sports"
  on public.sports for select
  to authenticated
  using (true);

create policy "Signed-in users can read profiles"
  on public.profiles for select
  to authenticated
  using (true);

create policy "Users can create their own profile"
  on public.profiles for insert
  to authenticated
  with check (id = (select auth.uid()));

create policy "Users can update their own profile"
  on public.profiles for update
  to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- No delete policy: a profile goes away only when its auth user is deleted
-- (cascade), through the account-deletion Edge Function.

create policy "Signed-in users can read profile sports"
  on public.profile_sports for select
  to authenticated
  using (true);

create policy "Users can add active sports to their own profile"
  on public.profile_sports for insert
  to authenticated
  with check (
    profile_id = (select auth.uid())
    and exists (select 1 from public.sports s where s.slug = sport_slug and s.is_active)
  );

create policy "Users can change their own skill levels"
  on public.profile_sports for update
  to authenticated
  using (profile_id = (select auth.uid()))
  with check (profile_id = (select auth.uid()));

create policy "Users can remove their own sports"
  on public.profile_sports for delete
  to authenticated
  using (profile_id = (select auth.uid()));
