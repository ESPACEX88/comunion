DROP POLICY IF EXISTS prayers_member_all ON public.prayers;

CREATE POLICY prayers_select_duo ON public.prayers
  FOR SELECT TO authenticated
  USING (is_duo_member(duo_id));

CREATE POLICY prayers_insert_own ON public.prayers
  FOR INSERT TO authenticated
  WITH CHECK (author_id = auth.uid() AND is_duo_member(duo_id));

CREATE POLICY prayers_update_duo ON public.prayers
  FOR UPDATE TO authenticated
  USING (is_duo_member(duo_id))
  WITH CHECK (is_duo_member(duo_id));

CREATE POLICY prayers_delete_own ON public.prayers
  FOR DELETE TO authenticated
  USING (author_id = auth.uid() AND is_duo_member(duo_id));
