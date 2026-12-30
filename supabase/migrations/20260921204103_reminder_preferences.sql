-- Reminder preferences per user (local scheduling driven by client)

create table public.reminder_prefs (
  user_id uuid primary key references public.profiles (id) on delete cascade,
  solo_enabled boolean not null default true,
  solo_hour integer not null default 7 check (solo_hour >= 0 and solo_hour <= 23),
  solo_minute integer not null default 0 check (solo_minute >= 0 and solo_minute <= 59),
  duo_enabled boolean not null default true,
  duo_hour integer not null default 20 check (duo_hour >= 0 and duo_hour <= 23),
  duo_minute integer not null default 0 check (duo_minute >= 0 and duo_minute <= 59),
  expo_push_token text,
  updated_at timestamptz not null default now()
);

alter table public.reminder_prefs enable row level security;

create policy "reminder_prefs_own_all"
  on public.reminder_prefs for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
