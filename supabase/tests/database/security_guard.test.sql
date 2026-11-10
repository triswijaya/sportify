-- Guards that cover every table and function in `public`, including ones added later.
--
-- Supabase gives anon and authenticated full rights on every new public table and
-- function. Each migration revokes them and grants back only what is needed, but
-- nothing stopped a migration from forgetting. These tests fail the build when one does.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;

select plan(7);

select is_empty(
  $$ select relname from pg_class
      where relnamespace = 'public'::regnamespace and relkind in ('r', 'p') and not relrowsecurity $$,
  'every table in public has row level security enabled'
);

select is_empty(
  $$ select table_name from information_schema.role_table_grants
      where grantee = 'anon' and table_schema = 'public' $$,
  'signed-out users have no privilege on any table'
);

select is_empty(
  $$ select table_name from information_schema.column_privileges
      where grantee = 'anon' and table_schema = 'public' $$,
  'signed-out users have no privilege on any column'
);

select is_empty(
  $$ select proname from pg_proc
      where pronamespace = 'public'::regnamespace and has_function_privilege('anon', oid, 'execute') $$,
  'signed-out users cannot run any function'
);

select is_empty(
  $$ select proname from pg_proc
      where pronamespace = 'public'::regnamespace and prosecdef
        and not coalesce(proconfig, '{}'::text[]) @> array['search_path=""'] $$,
  'every SECURITY DEFINER function pins an empty search_path'
);

select is_empty(
  $$ select table_name, privilege_type from information_schema.role_table_grants
      where grantee = 'authenticated' and table_schema = 'public'
        and privilege_type in ('TRUNCATE', 'TRIGGER', 'REFERENCES') $$,
  'signed-in users cannot truncate, add triggers to, or reference any table'
);

-- A policy with no TO clause applies to everyone, signed out included.
select is_empty(
  $$ select tablename, policyname from pg_policies
      where schemaname = 'public' and ('anon' = any(roles) or 'public' = any(roles)) $$,
  'every policy names the role it applies to; none covers signed-out users'
);

select * from finish();
rollback;
