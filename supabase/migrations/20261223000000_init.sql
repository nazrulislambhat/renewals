create table public.subscriptions (
  id uuid primary key,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  amount_minor bigint not null default 0 check (amount_minor >= 0),
  cycle text not null
    check (cycle in ('once', 'weekly', 'monthly', 'quarterly', 'yearly')),
  anchor_date date not null,
  color bigint not null,
  reminders integer[] not null default '{1440}'
    check (
      cardinality(reminders) <= 50
      and 0 <= all (reminders)
      and 525600 >= all (reminders)
    ),
  minute_of_day smallint not null default 540
    check (minute_of_day between 0 and 1439),
  note text not null default '' check (char_length(note) <= 500),
  created_at timestamptz not null default now()
);

create index subscriptions_user_id_idx on public.subscriptions (user_id);

alter table public.subscriptions enable row level security;

revoke all on public.subscriptions from anon;
grant select, insert, update, delete on public.subscriptions to authenticated;

create policy "Read own" on public.subscriptions
  for select to authenticated using ((select auth.uid()) = user_id);
create policy "Add own" on public.subscriptions
  for insert to authenticated with check ((select auth.uid()) = user_id);
create policy "Change own" on public.subscriptions
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "Delete own" on public.subscriptions
  for delete to authenticated using ((select auth.uid()) = user_id);

-- Lets a signed-in user erase only themselves. Their rows go with them.
create function public.delete_own_account() returns void
language sql security definer set search_path = ''
as $$
  delete from auth.users where id = (select auth.uid());
$$;

revoke all on function public.delete_own_account() from public, anon;
grant execute on function public.delete_own_account() to authenticated;
