-- LUGHZ 025 - FK indexes and RLS init-plan optimization.
-- Additive only: no player data, balances, progress, or content is changed.

begin;

-- Cover foreign-key columns used for joins, lookups, and parent-row maintenance.
create index if not exists idx_admin_content_audit_admin_id
  on public.admin_content_audit (admin_id);
create index if not exists idx_admob_hint_ad_sessions_level_id
  on public.admob_hint_ad_sessions (level_id);
create index if not exists idx_admob_reward_receipts_player_id
  on public.admob_reward_receipts (player_id);
create index if not exists idx_competitive_match_awards_player_id
  on public.competitive_match_awards (player_id);
create index if not exists idx_event_match_awards_match_id
  on public.event_match_awards (match_id);
create index if not exists idx_event_match_awards_player_id
  on public.event_match_awards (player_id);
create index if not exists idx_friendships_addressee_id
  on public.friendships (addressee_id);
create index if not exists idx_live_match_item_timers_level_id
  on public.live_match_item_timers (level_id);
create index if not exists idx_live_match_item_timers_player_id
  on public.live_match_item_timers (player_id);
create index if not exists idx_live_match_items_level_id
  on public.live_match_items (level_id);
create index if not exists idx_live_match_submissions_level_id
  on public.live_match_submissions (level_id);
create index if not exists idx_live_match_submissions_player_id
  on public.live_match_submissions (player_id);
create index if not exists idx_live_matches_player_one
  on public.live_matches (player_one);
create index if not exists idx_live_matches_player_two
  on public.live_matches (player_two);
create index if not exists idx_mission_progress_mission_id
  on public.mission_progress (mission_id);
create index if not exists idx_player_challenges_challenger_id
  on public.player_challenges (challenger_id);
create index if not exists idx_player_challenges_level_id
  on public.player_challenges (level_id);
create index if not exists idx_player_challenges_opponent_id
  on public.player_challenges (opponent_id);
create index if not exists idx_player_daily_level_completions_level_id
  on public.player_daily_level_completions (level_id);
create index if not exists idx_player_event_scores_player_id
  on public.player_event_scores (player_id);
create index if not exists idx_player_game_sessions_level_id
  on public.player_game_sessions (level_id);
create index if not exists idx_player_hint_unlocks_level_id
  on public.player_hint_unlocks (level_id);
create index if not exists idx_player_level_attempts_level_id
  on public.player_level_attempts (level_id);
create index if not exists idx_player_progress_level_id
  on public.player_progress (level_id);
create index if not exists idx_season_results_player_id
  on public.season_results (player_id);
create index if not exists idx_season_reward_claims_player_id
  on public.season_reward_claims (player_id);
create index if not exists idx_season_reward_claims_reward_id
  on public.season_reward_claims (reward_id);
create index if not exists idx_wallet_ledger_player_id
  on public.wallet_ledger (player_id);
create index if not exists idx_worlds_unlock_after
  on public.worlds (unlock_after);

-- Evaluate auth.uid() once per statement rather than once for each candidate
-- row. These ALTER POLICY statements preserve the existing command and roles.
alter policy "admins see own admin record" on public.admin_users
  using (user_id = (select auth.uid()));

alter policy "participants view friendships" on public.friendships
  using (requester_id = (select auth.uid()) or addressee_id = (select auth.uid()));

alter policy "live match participants read" on public.live_matches
  using ((select auth.uid()) = player_one or (select auth.uid()) = player_two);

alter policy "live match participants see items" on public.live_match_items
  using (exists (
    select 1 from public.live_matches as m
    where m.id = live_match_items.match_id
      and ((select auth.uid()) = m.player_one or (select auth.uid()) = m.player_two)
  ));

alter policy "live match participants see submissions" on public.live_match_submissions
  using (exists (
    select 1 from public.live_matches as m
    where m.id = live_match_submissions.match_id
      and ((select auth.uid()) = m.player_one or (select auth.uid()) = m.player_two)
  ));

alter policy "own mission progress visible" on public.mission_progress
  using (player_id = (select auth.uid()));

alter policy "own achievements visible" on public.player_achievements
  using (player_id = (select auth.uid()));

alter policy "challenge participants read" on public.player_challenges
  using (challenger_id = (select auth.uid()) or opponent_id = (select auth.uid()));

alter policy "own daily activity visible" on public.player_daily_activity
  using (player_id = (select auth.uid()));

alter policy "own daily claims visible" on public.player_daily_claims
  using (player_id = (select auth.uid()));

alter policy "own hint unlocks visible" on public.player_hint_unlocks
  using (player_id = (select auth.uid()));

alter policy "own hint wallet visible" on public.player_hint_wallets
  using (player_id = (select auth.uid()));

alter policy "own progress visible" on public.player_progress
  using (player_id = (select auth.uid()));

alter policy "own weekly claims visible" on public.player_weekly_claims
  using (player_id = (select auth.uid()));

alter policy "own profile update" on public.profiles
  using (id = (select auth.uid()));

alter policy "own profile visible" on public.profiles
  using (id = (select auth.uid()));

alter policy "own ledger visible" on public.wallet_ledger
  using (player_id = (select auth.uid()));

alter policy "own wallet visible" on public.wallets
  using (player_id = (select auth.uid()));

commit;
