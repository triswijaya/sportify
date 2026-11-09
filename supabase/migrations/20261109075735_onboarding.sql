-- Onboarding: the only way to create a profile, all or nothing.
-- Builds on 20261108054917_profiles.sql, which noted this as the next step.
--
-- A profile used to be inserted by the client, then its sports in a second
-- request. If the second failed, the user was "onboarded" with no sports.
-- Now one function creates the profile, its sports and its goals together.

-- ---------------------------------------------------------------------------
-- Goals: why the user plays. Pick at least one during onboarding.
-- ---------------------------------------------------------------------------

create type public.play_goal as enum (
  'just_for_fun',
  'get_fitter',
  'train_seriously',
  'meet_new_people',
  'join_games_instantly',
  'host_games',
  'stay_active',
  'find_practice_partner',
  'discover_courts',
  'others'
);

-- Empty only for rows made outside the API; complete_onboarding() requires at
-- least one. The check keeps the list bounded and duplicate-free in practice
-- (the function removes duplicates, and the enum has 10 values).
alter table public.profiles
  add column goals public.play_goal[] not null default '{}'
  check (cardinality(goals) <= 10);

-- ---------------------------------------------------------------------------
-- complete_onboarding()
--
-- p_sports is a JSON list such as
--   [{"sport": "badminton", "level": "intermediate"}, ...]
-- with 1 to 3 different, active sports. Errors use their own SQLSTATE so the
-- app maps them without parsing text:
--   ON001 already onboarded, ON002 invalid sports, ON003 no goals.
-- Field errors (bad username, name or bio) surface as the table's own check
-- and unique violations (23514, 23505), and a level outside the scale as 22P02.
-- ---------------------------------------------------------------------------

create function public.complete_onboarding(
  p_username      text,
  p_display_name  text,
  p_bio           text,
  p_sports        jsonb,
  p_goals         public.play_goal[]
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_goals    public.play_goal[];
  v_total    int;
  v_distinct int;
  v_valid    int;
begin
  if v_uid is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;

  -- Sorted and without duplicates; a null or empty list gives an empty array.
  v_goals := array(select distinct g from unnest(p_goals) as g order by g);
  if cardinality(v_goals) = 0 then
    raise exception 'choose at least one goal' using errcode = 'ON003';
  end if;

  -- ON CONFLICT covers a double tap or a retried request: the second call waits
  -- for the first, then finds the profile and stops. A taken username is a
  -- different conflict and still raises 23505.
  insert into public.profiles (id, username, display_name, bio, goals)
  values (v_uid, p_username, p_display_name, p_bio, v_goals)
  on conflict (id) do nothing;

  if not found then
    raise exception 'onboarding already completed' using errcode = 'ON001';
  end if;

  -- Checked after the profile insert on purpose: if the sports are invalid, the
  -- exception rolls the profile back, so there is never a profile without sports.
  if jsonb_typeof(p_sports) is distinct from 'array' then
    raise exception 'sports must be a list' using errcode = 'ON002';
  end if;

  select count(*),
         count(distinct s.sport),
         count(*) filter (where sp.slug is not null and s.level is not null)
    into v_total, v_distinct, v_valid
    from jsonb_to_recordset(p_sports) as s(sport text, level public.skill_level)
    left join public.sports sp on sp.slug = s.sport and sp.is_active;

  if v_total not between 1 and 3 or v_total <> v_distinct or v_total <> v_valid then
    raise exception 'choose 1 to 3 different active sports, each with a level' using errcode = 'ON002';
  end if;

  insert into public.profile_sports (profile_id, sport_slug, skill_level)
  select v_uid, s.sport, s.level
    from jsonb_to_recordset(p_sports) as s(sport text, level public.skill_level);
end;
$$;

-- ---------------------------------------------------------------------------
-- Privileges: clients no longer create profiles directly.
-- Revoking the table-level privilege also removes the column-level grant, and
-- the insert policy becomes dead code, so it goes too. Updating goals comes
-- with the profile edit screen.
-- ---------------------------------------------------------------------------

revoke insert on table public.profiles from authenticated;
drop policy "Users can create their own profile" on public.profiles;

revoke execute on function public.complete_onboarding(text, text, text, jsonb, public.play_goal[]) from public, anon;
grant execute on function public.complete_onboarding(text, text, text, jsonb, public.play_goal[]) to authenticated;
