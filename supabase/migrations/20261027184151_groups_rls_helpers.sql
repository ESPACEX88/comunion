create or replace function public.is_group_member(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = auth.uid()
  );
$$;

create or replace function public.is_group_owner(p_group_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $$
  select exists (
    select 1 from public.group_members
    where group_id = p_group_id and user_id = auth.uid() and role = 'owner'
  );
$$;

alter table public.groups enable row level security;
alter table public.group_members enable row level security;
alter table public.group_plans enable row level security;
alter table public.group_plan_days enable row level security;
alter table public.group_plan_completions enable row level security;
alter table public.group_prayers enable row level security;
alter table public.group_prayer_marks enable row level security;
alter table public.group_verse_comments enable row level security;
alter table public.group_challenges enable row level security;
alter table public.group_challenge_checkins enable row level security;

create policy groups_select_member on public.groups for select to authenticated
  using (public.is_group_member(id));
create policy groups_update_owner on public.groups for update to authenticated
  using (public.is_group_owner(id))
  with check (public.is_group_owner(id));

create policy group_members_select on public.group_members for select to authenticated
  using (public.is_group_member(group_id) or user_id = auth.uid());

create policy group_plans_select on public.group_plans for select to authenticated
  using (public.is_group_member(group_id));
create policy group_plans_write_owner on public.group_plans for all to authenticated
  using (public.is_group_owner(group_id))
  with check (public.is_group_owner(group_id));

create policy group_plan_days_select on public.group_plan_days for select to authenticated
  using (exists (select 1 from public.group_plans p where p.id = plan_id and public.is_group_member(p.group_id)));
create policy group_plan_days_write_owner on public.group_plan_days for all to authenticated
  using (exists (select 1 from public.group_plans p where p.id = plan_id and public.is_group_owner(p.group_id)))
  with check (exists (select 1 from public.group_plans p where p.id = plan_id and public.is_group_owner(p.group_id)));

create policy group_plan_completions_select on public.group_plan_completions for select to authenticated
  using (exists (select 1 from public.group_plans p where p.id = plan_id and public.is_group_member(p.group_id)));
create policy group_plan_completions_insert_own on public.group_plan_completions for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.group_plans p where p.id = plan_id and public.is_group_member(p.group_id))
  );
create policy group_plan_completions_delete_own on public.group_plan_completions for delete to authenticated
  using (user_id = auth.uid());

create policy group_prayers_select on public.group_prayers for select to authenticated
  using (public.is_group_member(group_id));
create policy group_prayers_insert_own on public.group_prayers for insert to authenticated
  with check (author_id = auth.uid() and public.is_group_member(group_id));
create policy group_prayers_update_own on public.group_prayers for update to authenticated
  using (author_id = auth.uid())
  with check (author_id = auth.uid());
create policy group_prayers_delete_own on public.group_prayers for delete to authenticated
  using (author_id = auth.uid());

create policy group_prayer_marks_select on public.group_prayer_marks for select to authenticated
  using (exists (select 1 from public.group_prayers p where p.id = prayer_id and public.is_group_member(p.group_id)));
create policy group_prayer_marks_insert_own on public.group_prayer_marks for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.group_prayers p where p.id = prayer_id and public.is_group_member(p.group_id))
  );
create policy group_prayer_marks_delete_own on public.group_prayer_marks for delete to authenticated
  using (user_id = auth.uid());

create policy group_verse_comments_select on public.group_verse_comments for select to authenticated
  using (public.is_group_member(group_id));
create policy group_verse_comments_insert_own on public.group_verse_comments for insert to authenticated
  with check (author_id = auth.uid() and public.is_group_member(group_id));
create policy group_verse_comments_delete_own on public.group_verse_comments for delete to authenticated
  using (author_id = auth.uid());

create policy group_challenges_select on public.group_challenges for select to authenticated
  using (public.is_group_member(group_id));
create policy group_challenges_write_owner on public.group_challenges for insert to authenticated
  with check (public.is_group_owner(group_id) and created_by = auth.uid());
create policy group_challenges_update_owner on public.group_challenges for update to authenticated
  using (public.is_group_owner(group_id))
  with check (public.is_group_owner(group_id));

create policy group_challenge_checkins_select on public.group_challenge_checkins for select to authenticated
  using (exists (select 1 from public.group_challenges c where c.id = challenge_id and public.is_group_member(c.group_id)));
create policy group_challenge_checkins_write_own on public.group_challenge_checkins for insert to authenticated
  with check (
    user_id = auth.uid()
    and exists (select 1 from public.group_challenges c where c.id = challenge_id and public.is_group_member(c.group_id))
  );
create policy group_challenge_checkins_update_own on public.group_challenge_checkins for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
