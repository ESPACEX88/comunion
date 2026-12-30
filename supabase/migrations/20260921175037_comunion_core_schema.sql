-- Comunión core schema: profiles, duos, invites, plans, streaks, check-ins, prayers, heart verses

create extension if not exists "pgcrypto";

-- Profiles (1:1 with auth.users)
create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

create policy "profiles_select_authenticated"
  on public.profiles for select
  to authenticated
  using (true);

create policy "profiles_insert_own"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

create policy "profiles_update_own"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id)
  with check (auth.uid() = id);

-- Auto-create profile on signup
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'display_name', split_part(new.email, '@', 1), 'Amigo')
  );
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Duos (intimate pair)
create table public.duos (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Nosotros',
  invite_code text not null unique,
  created_by uuid not null references public.profiles (id) on delete restrict,
  created_at timestamptz not null default now()
);

create table public.duo_members (
  duo_id uuid not null references public.duos (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (duo_id, user_id)
);

create unique index duo_members_one_active_duo_per_user
  on public.duo_members (user_id);

alter table public.duos enable row level security;
alter table public.duo_members enable row level security;

create or replace function public.is_duo_member(p_duo_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.duo_members
    where duo_id = p_duo_id and user_id = auth.uid()
  );
$$;

create policy "duos_select_member"
  on public.duos for select
  to authenticated
  using (public.is_duo_member(id) or created_by = auth.uid());

create policy "duos_insert_authenticated"
  on public.duos for insert
  to authenticated
  with check (created_by = auth.uid());

create policy "duos_update_member"
  on public.duos for update
  to authenticated
  using (public.is_duo_member(id));

create policy "duo_members_select_same_duo"
  on public.duo_members for select
  to authenticated
  using (public.is_duo_member(duo_id) or user_id = auth.uid());

create policy "duo_members_insert_self"
  on public.duo_members for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "duo_members_delete_self"
  on public.duo_members for delete
  to authenticated
  using (user_id = auth.uid());

-- Reading plans (shared duo plan)
create table public.plans (
  id uuid primary key default gen_random_uuid(),
  duo_id uuid not null references public.duos (id) on delete cascade,
  title text not null,
  description text,
  days integer not null check (days > 0),
  starts_on date not null default (timezone('America/Guatemala', now()))::date,
  grace_days_per_week integer not null default 1 check (grace_days_per_week >= 0),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.plan_days (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.plans (id) on delete cascade,
  day_number integer not null check (day_number > 0),
  scripture_ref text not null,
  prompt text,
  unique (plan_id, day_number)
);

create table public.plan_completions (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.plans (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  day_number integer not null,
  completed_on date not null default (timezone('America/Guatemala', now()))::date,
  used_grace boolean not null default false,
  created_at timestamptz not null default now(),
  unique (plan_id, user_id, day_number)
);

create table public.plan_answers (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.plans (id) on delete cascade,
  day_number integer not null,
  user_id uuid not null references public.profiles (id) on delete cascade,
  answer text not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (plan_id, day_number, user_id)
);

alter table public.plans enable row level security;
alter table public.plan_days enable row level security;
alter table public.plan_completions enable row level security;
alter table public.plan_answers enable row level security;

create policy "plans_member_all"
  on public.plans for all
  to authenticated
  using (public.is_duo_member(duo_id))
  with check (public.is_duo_member(duo_id));

create policy "plan_days_member_select"
  on public.plan_days for select
  to authenticated
  using (exists (
    select 1 from public.plans p
    where p.id = plan_id and public.is_duo_member(p.duo_id)
  ));

create policy "plan_days_member_write"
  on public.plan_days for all
  to authenticated
  using (exists (
    select 1 from public.plans p
    where p.id = plan_id and public.is_duo_member(p.duo_id)
  ))
  with check (exists (
    select 1 from public.plans p
    where p.id = plan_id and public.is_duo_member(p.duo_id)
  ));

create policy "plan_completions_member_all"
  on public.plan_completions for all
  to authenticated
  using (exists (
    select 1 from public.plans p
    where p.id = plan_id and public.is_duo_member(p.duo_id)
  ))
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.plans p
      where p.id = plan_id and public.is_duo_member(p.duo_id)
    )
  );

create policy "plan_answers_member_all"
  on public.plan_answers for all
  to authenticated
  using (exists (
    select 1 from public.plans p
    where p.id = plan_id and public.is_duo_member(p.duo_id)
  ))
  with check (
    user_id = auth.uid()
    and exists (
      select 1 from public.plans p
      where p.id = plan_id and public.is_duo_member(p.duo_id)
    )
  );

-- Spiritual check-ins
create table public.check_ins (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  duo_id uuid references public.duos (id) on delete set null,
  mood text not null,
  note text,
  checked_on date not null default (timezone('America/Guatemala', now()))::date,
  created_at timestamptz not null default now(),
  unique (user_id, checked_on)
);

alter table public.check_ins enable row level security;

create policy "check_ins_select_duo_or_own"
  on public.check_ins for select
  to authenticated
  using (
    user_id = auth.uid()
    or (duo_id is not null and public.is_duo_member(duo_id))
  );

create policy "check_ins_insert_own"
  on public.check_ins for insert
  to authenticated
  with check (user_id = auth.uid());

create policy "check_ins_update_own"
  on public.check_ins for update
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Mutual prayers
create table public.prayers (
  id uuid primary key default gen_random_uuid(),
  duo_id uuid not null references public.duos (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  body text not null,
  for_partner boolean not null default true,
  is_answered boolean not null default false,
  created_at timestamptz not null default now()
);

alter table public.prayers enable row level security;

create policy "prayers_member_all"
  on public.prayers for all
  to authenticated
  using (public.is_duo_member(duo_id))
  with check (
    author_id = auth.uid()
    and public.is_duo_member(duo_id)
  );

-- Heart verses (mural)
create table public.heart_verses (
  id uuid primary key default gen_random_uuid(),
  duo_id uuid not null references public.duos (id) on delete cascade,
  author_id uuid not null references public.profiles (id) on delete cascade,
  reference text not null,
  text text not null,
  note text,
  created_at timestamptz not null default now()
);

alter table public.heart_verses enable row level security;

create policy "heart_verses_member_all"
  on public.heart_verses for all
  to authenticated
  using (public.is_duo_member(duo_id))
  with check (
    author_id = auth.uid()
    and public.is_duo_member(duo_id)
  );

-- Helper: create duo with invite code and add creator as owner
create or replace function public.create_duo(p_name text default 'Nosotros')
returns public.duos
language plpgsql
security definer
set search_path = public
as $$
declare
  v_duo public.duos;
  v_code text;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.duos where invite_code = v_code);
  end loop;

  insert into public.duos (name, invite_code, created_by)
  values (coalesce(nullif(trim(p_name), ''), 'Nosotros'), v_code, auth.uid())
  returning * into v_duo;

  insert into public.duo_members (duo_id, user_id, role)
  values (v_duo.id, auth.uid(), 'owner');

  return v_duo;
end;
$$;

create or replace function public.join_duo(p_code text)
returns public.duos
language plpgsql
security definer
set search_path = public
as $$
declare
  v_duo public.duos;
  v_count integer;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;

  select * into v_duo
  from public.duos
  where invite_code = upper(trim(p_code));

  if v_duo.id is null then
    raise exception 'Código inválido';
  end if;

  select count(*) into v_count from public.duo_members where duo_id = v_duo.id;
  if v_count >= 2 then
    raise exception 'Este dúo ya está completo';
  end if;

  insert into public.duo_members (duo_id, user_id, role)
  values (v_duo.id, auth.uid(), 'member')
  on conflict do nothing;

  return v_duo;
end;
$$;

grant execute on function public.create_duo(text) to authenticated;
grant execute on function public.join_duo(text) to authenticated;
