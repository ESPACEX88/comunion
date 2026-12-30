create table if not exists public.group_members (
  group_id uuid not null references public.groups(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'member')),
  joined_at timestamptz not null default now(),
  primary key (group_id, user_id)
);
create index if not exists group_members_user_idx on public.group_members (user_id);
create index if not exists group_members_group_idx on public.group_members (group_id);

create table if not exists public.group_plans (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  title text not null,
  description text,
  days integer not null,
  starts_on date not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create unique index if not exists group_plans_one_active on public.group_plans (group_id) where is_active;
create index if not exists group_plans_group_idx on public.group_plans (group_id);

create table if not exists public.group_plan_days (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.group_plans(id) on delete cascade,
  day_number integer not null,
  scripture_ref text not null,
  prompt text,
  unique (plan_id, day_number)
);
create index if not exists group_plan_days_plan_idx on public.group_plan_days (plan_id);

create table if not exists public.group_plan_completions (
  id uuid primary key default gen_random_uuid(),
  plan_id uuid not null references public.group_plans(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  day_number integer not null,
  completed_on date not null default (timezone('America/Guatemala', now()))::date,
  used_grace boolean not null default false,
  created_at timestamptz not null default now(),
  unique (plan_id, user_id, completed_on)
);
create index if not exists group_plan_completions_plan_idx on public.group_plan_completions (plan_id);
create index if not exists group_plan_completions_user_idx on public.group_plan_completions (user_id);
create index if not exists group_plan_completions_day_idx on public.group_plan_completions (plan_id, completed_on);

create table if not exists public.group_prayers (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  is_anonymous boolean not null default false,
  is_answered boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists group_prayers_group_idx on public.group_prayers (group_id, created_at desc);

create table if not exists public.group_prayer_marks (
  prayer_id uuid not null references public.group_prayers(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (prayer_id, user_id)
);
create index if not exists group_prayer_marks_user_idx on public.group_prayer_marks (user_id);

create table if not exists public.group_verse_comments (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  day_key date not null,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  created_at timestamptz not null default now()
);
create index if not exists group_verse_comments_day_idx on public.group_verse_comments (group_id, day_key, created_at);

create table if not exists public.group_challenges (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references public.groups(id) on delete cascade,
  week_start date not null,
  challenge_key text not null,
  title text not null,
  body text not null,
  target integer not null default 1,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (group_id, week_start)
);
create index if not exists group_challenges_group_idx on public.group_challenges (group_id, week_start desc);

create table if not exists public.group_challenge_checkins (
  challenge_id uuid not null references public.group_challenges(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  progress integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (challenge_id, user_id)
);
create index if not exists group_challenge_checkins_user_idx on public.group_challenge_checkins (user_id);
