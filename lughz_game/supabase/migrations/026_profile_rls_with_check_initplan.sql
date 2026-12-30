-- LUGHZ 026 - finish the profile UPDATE RLS init-plan optimization.
-- Preserves the existing owner-only USING and WITH CHECK semantics.

begin;

alter policy "own profile update" on public.profiles
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

commit;
