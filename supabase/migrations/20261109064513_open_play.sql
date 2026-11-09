-- Open play: games anyone can join until they are full.
-- Decisions and trade-offs: docs/adr/0003-open-play.md

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table public.open_plays (
  id           uuid primary key default gen_random_uuid(),
  -- Defaults to the caller, so clients never send (or spoof) a host.
  host_id      uuid not null default auth.uid()
               references public.profiles (id) on delete cascade,
  sport_slug   text not null
               references public.sports (slug),
  title        text not null
               check (title = btrim(title) and char_length(title) between 1 and 60),
  starts_at    timestamptz not null,
  -- shortcut: free text for now, a real location arrives with discovery
  venue_name   text not null
               check (venue_name = btrim(venue_name) and char_length(venue_name) between 1 and 80),
  -- Counts the host, who takes the first slot.
  max_players  smallint not null
               check (max_players between 2 and 100),
  created_at   timestamptz not null default now()
);

comment on table public.open_plays is 'A game open for others to join. Capacity includes the host.';

-- Browsing lists upcoming games of one sport.
create index open_plays_sport_starts_idx on public.open_plays (sport_slug, starts_at);

-- No current_players column on purpose: join_open_play() counts rows under a
-- lock, so there is no counter that can drift from the real participants.
create table public.open_play_participants (
  open_play_id  uuid not null
                references public.open_plays (id) on delete cascade,
  profile_id    uuid not null
                references public.profiles (id) on delete cascade,
  joined_at     timestamptz not null default now(),
  primary key (open_play_id, profile_id)
);

comment on table public.open_play_participants is 'Who is in an open play. Written only by the database, never directly by clients.';

-- "My games" and the cascade when a profile is deleted.
create index open_play_participants_profile_idx on public.open_play_participants (profile_id);

-- The host always holds the first slot, so counting rows is the whole truth.
create function public.add_host_as_participant()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.open_play_participants (open_play_id, profile_id)
  values (new.id, new.host_id);
  return new;
end;
$$;

create trigger open_plays_add_host
  after insert on public.open_plays
  for each row execute function public.add_host_as_participant();

-- ---------------------------------------------------------------------------
-- join_open_play(): the only way into a game
--
-- Errors use their own SQLSTATE so the app maps them without parsing text:
--   OP001 full, OP002 already started, OP003 not found.
-- ---------------------------------------------------------------------------

create function public.join_open_play(p_open_play_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid  uuid := auth.uid();
  v_play public.open_plays;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- Joins to the same game queue here, one at a time. A waiting join re-reads
  -- the participants after the earlier one commits (READ COMMITTED), so the
  -- count below is never stale. NO KEY UPDATE is enough to serialize joins
  -- and does not block unrelated foreign-key checks on this row.
  select * into v_play
    from public.open_plays
    where id = p_open_play_id
    for no key update;

  if not found then
    raise exception 'open play not found' using errcode = 'OP003';
  end if;

  -- Already in: succeed without changes, so a retried request is safe.
  if exists (
    select 1 from public.open_play_participants
    where open_play_id = p_open_play_id and profile_id = v_uid
  ) then
    return;
  end if;

  if v_play.starts_at <= now() then
    raise exception 'open play already started' using errcode = 'OP002';
  end if;

  if (select count(*) from public.open_play_participants
      where open_play_id = p_open_play_id) >= v_play.max_players then
    raise exception 'open play is full' using errcode = 'OP001';
  end if;

  insert into public.open_play_participants (open_play_id, profile_id)
  values (p_open_play_id, v_uid);
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: deny by default, then grant only what clients may touch.
-- Clients cannot write participants or change a game after creating it.
-- ---------------------------------------------------------------------------

revoke all on table public.open_plays, public.open_play_participants from anon, authenticated;

grant select on table public.open_plays to authenticated;
grant insert (sport_slug, title, starts_at, venue_name, max_players) on table public.open_plays to authenticated;

grant select on table public.open_play_participants to authenticated;

revoke execute on function public.add_host_as_participant() from public, anon, authenticated;
revoke execute on function public.join_open_play(uuid) from public, anon;
grant execute on function public.join_open_play(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- Row Level Security
-- ---------------------------------------------------------------------------

alter table public.open_plays enable row level security;
alter table public.open_play_participants enable row level security;

create policy "Signed-in users can read open plays"
  on public.open_plays for select
  to authenticated
  using (true);

create policy "Users can host open plays in active sports"
  on public.open_plays for insert
  to authenticated
  with check (
    host_id = (select auth.uid())
    and starts_at > now()
    and exists (select 1 from public.sports s where s.slug = sport_slug and s.is_active)
  );

create policy "Signed-in users can read participants"
  on public.open_play_participants for select
  to authenticated
  using (true);

-- No insert, update or delete policy on participants: join_open_play() writes
-- them as the table owner. Leaving and cancelling come with their own functions.
