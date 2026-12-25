-- What someone answered: keep it, cancel it, paid, or ask later. decided_on is
-- the payment it was about, and ask_on the day to ask again.
alter table public.subscriptions
  add column ask text check (ask in ('keep', 'pay')),
  add column decision text not null default 'none'
    check (decision in ('none', 'keep', 'paid', 'later', 'cancelling', 'cancelled')),
  add column decided_on date,
  add column ask_on date;
