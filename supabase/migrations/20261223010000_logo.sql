-- '' automatic, 'none', 'brand:<slug>' or 'img:<base64 png>'.
alter table public.subscriptions
  add column logo text not null default ''
  check (char_length(logo) <= 200000);
