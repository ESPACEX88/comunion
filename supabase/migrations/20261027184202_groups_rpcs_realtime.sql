create or replace function public.group_new_code()
returns text
language plpgsql
set search_path to 'public'
as $$
declare
  v_code text;
begin
  loop
    v_code := upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 6));
    exit when not exists (select 1 from public.groups where invite_code = v_code);
  end loop;
  return v_code;
end;
$$;

create or replace function public.create_group(p_name text, p_emoji text default '✦', p_color text default 'amber')
returns public.groups
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_group public.groups;
  v_name text;
  v_emoji text;
  v_color text;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  v_name := nullif(trim(p_name), '');
  if v_name is null or char_length(v_name) < 2 then
    raise exception 'Poné un nombre para el grupo.';
  end if;
  if char_length(v_name) > 48 then
    raise exception 'El nombre es muy largo.';
  end if;
  v_emoji := coalesce(nullif(trim(p_emoji), ''), '✦');
  v_color := coalesce(nullif(trim(p_color), ''), 'amber');
  if v_color not in ('amber', 'olive', 'terracotta', 'gold', 'dusk') then
    v_color := 'amber';
  end if;
  insert into public.groups (name, emoji, color, invite_code, created_by)
  values (v_name, v_emoji, v_color, public.group_new_code(), auth.uid())
  returning * into v_group;
  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, auth.uid(), 'owner');
  return v_group;
end;
$$;

create or replace function public.join_group(p_code text)
returns public.groups
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_group public.groups;
  v_count integer;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  select * into v_group from public.groups where invite_code = upper(trim(p_code));
  if v_group.id is null then
    raise exception 'Código inválido.';
  end if;
  if exists (select 1 from public.group_members where group_id = v_group.id and user_id = auth.uid()) then
    return v_group;
  end if;
  select count(*) into v_count from public.group_members where group_id = v_group.id;
  if v_count >= 30 then
    raise exception 'Este grupo ya está lleno.';
  end if;
  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, auth.uid(), 'member');
  return v_group;
end;
$$;

create or replace function public.leave_group(p_group_id uuid)
returns void
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_left integer;
  v_next uuid;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if not exists (select 1 from public.group_members where group_id = p_group_id and user_id = auth.uid()) then
    return;
  end if;
  delete from public.group_members where group_id = p_group_id and user_id = auth.uid();
  select count(*) into v_left from public.group_members where group_id = p_group_id;
  if v_left = 0 then
    delete from public.groups where id = p_group_id;
    return;
  end if;
  if not exists (select 1 from public.group_members where group_id = p_group_id and role = 'owner') then
    select user_id into v_next from public.group_members where group_id = p_group_id order by joined_at limit 1;
    update public.group_members set role = 'owner' where group_id = p_group_id and user_id = v_next;
  end if;
end;
$$;

create or replace function public.remove_group_member(p_group_id uuid, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path to 'public'
as $$
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if not public.is_group_owner(p_group_id) then
    raise exception 'Solo quien creó el grupo puede sacar a alguien.';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'Para salirte, usá Salir del grupo.';
  end if;
  delete from public.group_members where group_id = p_group_id and user_id = p_user_id;
end;
$$;

create or replace function public.rotate_group_code(p_group_id uuid)
returns text
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_code text;
begin
  if auth.uid() is null then
    raise exception 'Not authenticated';
  end if;
  if not public.is_group_owner(p_group_id) then
    raise exception 'Solo quien cuida el grupo puede renovar el código.';
  end if;
  v_code := public.group_new_code();
  update public.groups set invite_code = v_code, updated_at = now() where id = p_group_id;
  return v_code;
end;
$$;

grant execute on function public.is_group_member(uuid) to authenticated;
grant execute on function public.is_group_owner(uuid) to authenticated;
grant execute on function public.create_group(text, text, text) to authenticated;
grant execute on function public.join_group(text) to authenticated;
grant execute on function public.leave_group(uuid) to authenticated;
grant execute on function public.remove_group_member(uuid, uuid) to authenticated;
grant execute on function public.rotate_group_code(uuid) to authenticated;

revoke all on function public.is_group_member(uuid) from anon, public;
revoke all on function public.is_group_owner(uuid) from anon, public;
revoke all on function public.create_group(text, text, text) from anon, public;
revoke all on function public.join_group(text) from anon, public;
revoke all on function public.leave_group(uuid) from anon, public;
revoke all on function public.remove_group_member(uuid, uuid) from anon, public;
revoke all on function public.rotate_group_code(uuid) from anon, public;
revoke all on function public.group_new_code() from public, anon, authenticated;

grant select, insert, update, delete on public.groups to authenticated;
grant select, insert, update, delete on public.group_members to authenticated;
grant select, insert, update, delete on public.group_plans to authenticated;
grant select, insert, update, delete on public.group_plan_days to authenticated;
grant select, insert, update, delete on public.group_plan_completions to authenticated;
grant select, insert, update, delete on public.group_prayers to authenticated;
grant select, insert, update, delete on public.group_prayer_marks to authenticated;
grant select, insert, update, delete on public.group_verse_comments to authenticated;
grant select, insert, update, delete on public.group_challenges to authenticated;
grant select, insert, update, delete on public.group_challenge_checkins to authenticated;

alter table public.groups replica identity full;
alter table public.group_members replica identity full;
alter table public.group_plan_completions replica identity full;
alter table public.group_prayers replica identity full;
alter table public.group_prayer_marks replica identity full;
alter table public.group_verse_comments replica identity full;
alter table public.group_challenges replica identity full;
alter table public.group_challenge_checkins replica identity full;

do $$
begin
  begin alter publication supabase_realtime add table public.group_plan_completions; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_prayers; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_prayer_marks; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_verse_comments; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_challenges; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_challenge_checkins; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.group_members; exception when duplicate_object then null; end;
end;
$$;
