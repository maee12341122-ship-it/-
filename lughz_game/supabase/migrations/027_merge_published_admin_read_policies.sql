-- LUGHZ 027 - collapse overlapping published/admin SELECT policies.
-- Public users still see published rows only; authenticated admins retain
-- access to unpublished rows. No write policies or data are changed.

begin;

-- Worlds
alter policy "published worlds visible" on public.worlds to anon;
alter policy "admins read all worlds" on public.worlds
  using (is_published or public.is_lughz_admin());

-- Levels
alter policy "published levels visible" on public.levels to anon;
alter policy "admins read all levels" on public.levels
  using (is_published or public.is_lughz_admin());

-- Seasons
alter policy "published seasons visible" on public.seasons to anon;
alter policy "admins read all seasons" on public.seasons
  using ((is_published and now() < ends_at) or public.is_lughz_admin());

-- Events
alter policy "published events visible" on public.game_events to anon;
alter policy "admins read all events" on public.game_events
  using ((is_published and now() < ends_at) or public.is_lughz_admin());

commit;
