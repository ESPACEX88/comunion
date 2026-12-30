-- Grupos de iglesia: capa extra al dúo y a los amigos.
-- Un usuario puede estar en varios. Tope cómodo: 30.

create table if not exists public.groups (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  emoji text not null default '✦',
  color text not null default 'amber'
    check (color in ('amber', 'olive', 'terracotta', 'gold', 'dusk')),
  invite_code text not null unique,
  created_by uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
