-- What connecting asks about the accounts that are connected already.

-- The connected accounts of a person, to list their calendars again.
create function public.calendar_accounts_of(p_user uuid)
returns table (account_id text, access text)
language sql
stable
security definer
set search_path = ''
as $$
  select x.account_id, x.access
  from private.calendar_access x
  join public.calendar_accounts a on a.user_id = x.user_id and a.id = x.account_id
  where x.user_id = p_user and a.state = 'connected' and a.deleted_at is null;
$$;

-- Whether anyone has that Google account connected. Revoking an access to it takes
-- away theirs too, as calendar_to_undo says.
create function public.calendar_google_in_use(p_google_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.calendar_access where google_id = p_google_id);
$$;

revoke execute on function public.calendar_accounts_of(uuid) from public, anon, authenticated;
revoke execute on function public.calendar_google_in_use(text) from public, anon, authenticated;
grant execute on function public.calendar_accounts_of(uuid) to service_role;
grant execute on function public.calendar_google_in_use(text) to service_role;
