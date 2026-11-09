-- Swipes and matches: one row per pair of users.
-- Decisions and trade-offs: docs/adr/0004-swipes.md

create type public.swipe_choice as enum ('like', 'pass');

-- ---------------------------------------------------------------------------
-- One row per pair, smaller user id first.
--
-- Two people swiping on each other write to the same row, so a match cannot be
-- missed (each side sees the other's choice) and cannot be duplicated (the
-- primary key allows one row per pair).
-- ---------------------------------------------------------------------------

create table public.swipes (
  user_low     uuid not null references public.profiles (id) on delete cascade,
  user_high    uuid not null references public.profiles (id) on delete cascade,
  -- Null means that user has not swiped on the other yet.
  low_choice   public.swipe_choice,
  high_choice  public.swipe_choice,
  matched_at   timestamptz,
  created_at   timestamptz not null default now(),
  primary key (user_low, user_high),
  -- Also rules out swiping on yourself.
  check (user_low < user_high),
  -- A row exists only because someone swiped.
  check (low_choice is not null or high_choice is not null),
  -- A match is exactly "both liked"; coalesce turns "not decided yet" into false.
  check ((matched_at is not null) = coalesce(low_choice = 'like' and high_choice = 'like', false))
);

comment on table public.swipes is 'Swipe decisions between two users. Choices are private; clients can read only matches.';

-- The primary key serves "pairs where I am low"; this serves "where I am high".
create index swipes_user_high_idx on public.swipes (user_high);

-- ---------------------------------------------------------------------------
-- swipe(): record the caller's decision and report whether it is now a match.
--
-- One INSERT ... ON CONFLICT DO UPDATE does everything. If the other user's
-- transaction is still open on the same pair, this statement waits for it, then
-- updates the row it left, so it always sees their choice. That is what stops
-- two simultaneous likes from both missing each other.
-- The first decision is final (coalesce keeps the stored value), so a retried
-- or reordered request is harmless and returns the same answer.
-- ---------------------------------------------------------------------------

create function public.swipe(p_target_id uuid, p_choice public.swipe_choice)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := auth.uid();
  v_low     uuid := least(v_uid, p_target_id);
  v_high    uuid := greatest(v_uid, p_target_id);
  v_is_low  boolean := (v_uid = least(v_uid, p_target_id));
  v_matched boolean;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  insert into public.swipes as s (user_low, user_high, low_choice, high_choice)
  values (
    v_low, v_high,
    case when v_is_low then p_choice end,
    case when not v_is_low then p_choice end
  )
  on conflict (user_low, user_high) do update
    set low_choice  = coalesce(s.low_choice, excluded.low_choice),
        high_choice = coalesce(s.high_choice, excluded.high_choice),
        matched_at  = case
          when coalesce(s.low_choice, excluded.low_choice) = 'like'
           and coalesce(s.high_choice, excluded.high_choice) = 'like'
          then coalesce(s.matched_at, now())
        end
  returning s.matched_at is not null into v_matched;

  return v_matched;
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges and RLS
-- Clients cannot write swipes (only swipe() does) and can read only the three
-- columns that are safe: never the choices, so nobody learns who liked or
-- passed on them.
-- ---------------------------------------------------------------------------

revoke all on table public.swipes from anon, authenticated;
grant select (user_low, user_high, matched_at) on table public.swipes to authenticated;

revoke execute on function public.swipe(uuid, public.swipe_choice) from public, anon;
grant execute on function public.swipe(uuid, public.swipe_choice) to authenticated;

alter table public.swipes enable row level security;

create policy "Users can read their own matches"
  on public.swipes for select
  to authenticated
  using (
    matched_at is not null
    and (select auth.uid()) in (user_low, user_high)
  );
