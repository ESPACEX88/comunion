-- Wrap auth.uid() in (select ...) for initplan; unify plan_days permissive SELECT.

-- profiles
DROP POLICY IF EXISTS profiles_insert_own ON public.profiles;
CREATE POLICY profiles_insert_own ON public.profiles
  FOR INSERT TO authenticated
  WITH CHECK ((select auth.uid()) = id);

DROP POLICY IF EXISTS profiles_update_own ON public.profiles;
CREATE POLICY profiles_update_own ON public.profiles
  FOR UPDATE TO authenticated
  USING ((select auth.uid()) = id)
  WITH CHECK ((select auth.uid()) = id);

-- duos
DROP POLICY IF EXISTS duos_select_member ON public.duos;
CREATE POLICY duos_select_member ON public.duos
  FOR SELECT TO authenticated
  USING (is_duo_member(id) OR (created_by = (select auth.uid())));

DROP POLICY IF EXISTS duos_insert_authenticated ON public.duos;
CREATE POLICY duos_insert_authenticated ON public.duos
  FOR INSERT TO authenticated
  WITH CHECK (created_by = (select auth.uid()));

-- duo_members
DROP POLICY IF EXISTS duo_members_select_same_duo ON public.duo_members;
CREATE POLICY duo_members_select_same_duo ON public.duo_members
  FOR SELECT TO authenticated
  USING (is_duo_member(duo_id) OR (user_id = (select auth.uid())));

DROP POLICY IF EXISTS duo_members_insert_self ON public.duo_members;
CREATE POLICY duo_members_insert_self ON public.duo_members
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (select auth.uid()));

DROP POLICY IF EXISTS duo_members_delete_self ON public.duo_members;
CREATE POLICY duo_members_delete_self ON public.duo_members
  FOR DELETE TO authenticated
  USING (user_id = (select auth.uid()));

-- plan_completions
DROP POLICY IF EXISTS plan_completions_member_all ON public.plan_completions;
CREATE POLICY plan_completions_member_all ON public.plan_completions
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_completions.plan_id AND is_duo_member(p.duo_id)
    )
  )
  WITH CHECK (
    (user_id = (select auth.uid()))
    AND EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_completions.plan_id AND is_duo_member(p.duo_id)
    )
  );

-- plan_answers
DROP POLICY IF EXISTS plan_answers_member_all ON public.plan_answers;
CREATE POLICY plan_answers_member_all ON public.plan_answers
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_answers.plan_id AND is_duo_member(p.duo_id)
    )
  )
  WITH CHECK (
    (user_id = (select auth.uid()))
    AND EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_answers.plan_id AND is_duo_member(p.duo_id)
    )
  );

-- check_ins
DROP POLICY IF EXISTS check_ins_select_duo_or_own ON public.check_ins;
CREATE POLICY check_ins_select_duo_or_own ON public.check_ins
  FOR SELECT TO authenticated
  USING (
    (user_id = (select auth.uid()))
    OR ((duo_id IS NOT NULL) AND is_duo_member(duo_id))
  );

DROP POLICY IF EXISTS check_ins_insert_own ON public.check_ins;
CREATE POLICY check_ins_insert_own ON public.check_ins
  FOR INSERT TO authenticated
  WITH CHECK (user_id = (select auth.uid()));

DROP POLICY IF EXISTS check_ins_update_own ON public.check_ins;
CREATE POLICY check_ins_update_own ON public.check_ins
  FOR UPDATE TO authenticated
  USING (user_id = (select auth.uid()))
  WITH CHECK (user_id = (select auth.uid()));

-- heart_verses
DROP POLICY IF EXISTS heart_verses_member_all ON public.heart_verses;
CREATE POLICY heart_verses_member_all ON public.heart_verses
  FOR ALL TO authenticated
  USING (is_duo_member(duo_id))
  WITH CHECK ((author_id = (select auth.uid())) AND is_duo_member(duo_id));

-- prayers
DROP POLICY IF EXISTS prayers_insert_own ON public.prayers;
CREATE POLICY prayers_insert_own ON public.prayers
  FOR INSERT TO authenticated
  WITH CHECK ((author_id = (select auth.uid())) AND is_duo_member(duo_id));

DROP POLICY IF EXISTS prayers_delete_own ON public.prayers;
CREATE POLICY prayers_delete_own ON public.prayers
  FOR DELETE TO authenticated
  USING ((author_id = (select auth.uid())) AND is_duo_member(duo_id));

-- journal_entries
DROP POLICY IF EXISTS journal_own_all ON public.journal_entries;
CREATE POLICY journal_own_all ON public.journal_entries
  FOR ALL TO authenticated
  USING (user_id = (select auth.uid()))
  WITH CHECK (user_id = (select auth.uid()));

-- personal_plans
DROP POLICY IF EXISTS personal_plans_own_all ON public.personal_plans;
CREATE POLICY personal_plans_own_all ON public.personal_plans
  FOR ALL TO authenticated
  USING (user_id = (select auth.uid()))
  WITH CHECK (user_id = (select auth.uid()));

-- personal_plan_days
DROP POLICY IF EXISTS personal_plan_days_own_all ON public.personal_plan_days;
CREATE POLICY personal_plan_days_own_all ON public.personal_plan_days
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.personal_plans p
      WHERE p.id = personal_plan_days.plan_id AND p.user_id = (select auth.uid())
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.personal_plans p
      WHERE p.id = personal_plan_days.plan_id AND p.user_id = (select auth.uid())
    )
  );

-- personal_completions
DROP POLICY IF EXISTS personal_completions_own_all ON public.personal_completions;
CREATE POLICY personal_completions_own_all ON public.personal_completions
  FOR ALL TO authenticated
  USING (user_id = (select auth.uid()))
  WITH CHECK (user_id = (select auth.uid()));

-- reminder_prefs
DROP POLICY IF EXISTS reminder_prefs_own_all ON public.reminder_prefs;
CREATE POLICY reminder_prefs_own_all ON public.reminder_prefs
  FOR ALL TO authenticated
  USING (user_id = (select auth.uid()))
  WITH CHECK (user_id = (select auth.uid()));

-- plan_days: one ALL policy instead of SELECT + ALL (multiple permissive)
DROP POLICY IF EXISTS plan_days_member_select ON public.plan_days;
DROP POLICY IF EXISTS plan_days_member_write ON public.plan_days;
CREATE POLICY plan_days_member_all ON public.plan_days
  FOR ALL TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_days.plan_id AND is_duo_member(p.duo_id)
    )
  )
  WITH CHECK (
    EXISTS (
      SELECT 1 FROM public.plans p
      WHERE p.id = plan_days.plan_id AND is_duo_member(p.duo_id)
    )
  );
