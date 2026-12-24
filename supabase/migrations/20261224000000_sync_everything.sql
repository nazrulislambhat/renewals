-- When an item was last edited on a phone. A phone that was offline for a while
-- must not overwrite a newer edit made on another one.
alter table public.subscriptions
  add column edited_at timestamptz not null default now();

create function public.keep_newest_edit() returns trigger
language plpgsql set search_path = ''
as $$
begin
  -- A phone whose clock runs ahead must not block everyone else's edits.
  new.edited_at := least(new.edited_at, now());
  if tg_op = 'UPDATE' and new.edited_at < old.edited_at then
    return null;
  end if;
  return new;
end;
$$;

revoke all on function public.keep_newest_edit() from public, anon, authenticated;

create trigger keep_newest_edit
  before insert or update on public.subscriptions
  for each row execute function public.keep_newest_edit();

-- One row per person. The currency follows them to a new phone.
create table public.settings (
  user_id uuid primary key default auth.uid()
    references auth.users (id) on delete cascade,
  currency text not null check (currency in ('inr', 'usd', 'eur', 'gbp', 'nzd'))
);

alter table public.settings enable row level security;

revoke all on public.settings from anon;
grant select, insert, update, delete on public.settings to authenticated;

create policy "Read own" on public.settings
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Add own" on public.settings
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Change own" on public.settings
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Delete own" on public.settings
  for delete to authenticated using ((select auth.uid()) = user_id);
