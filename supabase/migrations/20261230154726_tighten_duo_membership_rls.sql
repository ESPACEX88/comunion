-- Duo membership is granted only by create_duo / join_duo (SECURITY DEFINER).
-- Direct INSERT let any authenticated user join any duo without the invite code.
drop policy if exists duo_members_insert_self on public.duo_members;

-- Check-ins stay personal when duo_id is null (the published app writes duoId: null).
-- A duo_id is allowed only for a current member of that duo.
drop policy if exists check_ins_insert_own on public.check_ins;
create policy check_ins_insert_own
  on public.check_ins
  for insert
  to authenticated
  with check (
    user_id = (select auth.uid())
    and (
      duo_id is null
      or public.is_duo_member(duo_id)
    )
  );

-- Upsert updates the same row; WITH CHECK stops reassigning duo_id to a foreign duo.
drop policy if exists check_ins_update_own on public.check_ins;
create policy check_ins_update_own
  on public.check_ins
  for update
  to authenticated
  using (user_id = (select auth.uid()))
  with check (
    user_id = (select auth.uid())
    and (
      duo_id is null
      or public.is_duo_member(duo_id)
    )
  );
