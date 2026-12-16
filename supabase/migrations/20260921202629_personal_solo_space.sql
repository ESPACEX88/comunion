-- Solo space: private journal + personal plans (independent of duo)

create table public.journal_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  entry_on date not null default (timezone('America/Guatemala', now()))::date,
  title text,
  body text not null,
  mood text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index journal_entries_user_on_idx
  on public.journal_entries (user_id, entry_on desc);

alter table public.journal_entries enable row level security;

create policy "journal_own_all"
  on public.journal_entries for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create table public.personal_plans (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  title text not null,
  description text,
  days integer not null check (days > 0),
  starts_on date not null default (timezone('America/Guatemala', now()))::date,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.personal_plan_days (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.personal_plans (id) on delete cascade,
  day_number integer not null check (day_number > 0),
  scripture_ref text not null,
  prompt text,
  unique (plan_id, day_number)
);

create table public.personal_completions (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.personal_plans (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  day_number integer not null,
  completed_on date not null default (timezone('America/Guatemala', now()))::date,
  note text,
  created_at timestamptz not null default now(),
  unique (plan_id, user_id, day_number)
);

create index personal_plans_user_active_idx
  on public.personal_plans (user_id)
  where is_active;

alter table public.personal_plans enable row level security;
alter table public.personal_plan_days enable row level security;
alter table public.personal_completions enable row level security;

create policy "personal_plans_own_all"
  on public.personal_plans for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

create policy "personal_plan_days_own_all"
  on public.personal_plan_days for all
  to authenticated
  using (exists (
    select 1 from public.personal_plans p
    where p.id = plan_id and p.user_id = auth.uid()
  ))
  with check (exists (
    select 1 from public.personal_plans p
    where p.id = plan_id and p.user_id = auth.uid()
  ));

create policy "personal_completions_own_all"
  on public.personal_completions for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Seed helper: start a simple 7-day personal "Salmos en solitario" if none active
create or replace function public.ensure_personal_salmos_plan()
returns public.personal_plans
language plpgsql
security definer
set search_path = public
as $$
declare
  v_plan public.personal_plans;
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_plan
  from public.personal_plans
  where user_id = v_uid and is_active
  order by created_at desc
  limit 1;

  if v_plan.id is not null then
    return v_plan;
  end if;

  insert into public.personal_plans (user_id, title, description, days)
  values (
    v_uid,
    'Salmos en solitario',
    'Siete días para leer y anotar lo que Dios te habla a vos.',
    7
  )
  returning * into v_plan;

  insert into public.personal_plan_days (plan_id, day_number, scripture_ref, prompt) values
    (v_plan.id, 1, 'Salmo 1', '¿En qué te está invitando el Señor a echar raíces?'),
    (v_plan.id, 2, 'Salmo 23', '¿Dónde necesitás hoy que Él te pastoree?'),
    (v_plan.id, 3, 'Salmo 27', '¿De qué miedo querés soltar la mano?'),
    (v_plan.id, 4, 'Salmo 46', '¿Dónde necesitás recordar que Él es tu refugio?'),
    (v_plan.id, 5, 'Salmo 51', '¿Qué querés poner delante de Él con honestidad?'),
    (v_plan.id, 6, 'Salmo 91', '¿En qué área pedís cobijo y cuidado?'),
    (v_plan.id, 7, 'Salmo 139', '¿Qué parte de vos querés que Él siga conociendo?');

  return v_plan;
end;
$$;

revoke execute on function public.ensure_personal_salmos_plan() from anon, public;
grant execute on function public.ensure_personal_salmos_plan() to authenticated;
