-- LUGHZ 024 - harden the public leaderboard and trigger-only functions.
-- Keeps the leaderboard metrics public while resolving display names through
-- the authenticated, relationship-scoped RPC. No player data is deleted.

begin;

create or replace view public.leaderboard_global
with (security_invoker = true) as
select
  s.player_id as player_id,
  null::text as display_name,
  s.xp,
  s.completed_levels,
  s.total_stars,
  s.competition_points,
  case
    when s.competition_points >= 3000 then 'diamond'::text
    when s.competition_points >= 1500 then 'platinum'::text
    when s.competition_points >= 750 then 'gold'::text
    when s.competition_points >= 250 then 'silver'::text
    else 'bronze'::text
  end as league,
  row_number() over (
    order by s.competition_points desc, s.xp desc, s.completed_levels desc
  ) as competition_rank
from public.player_stats as s
order by s.competition_points desc, s.xp desc, s.completed_levels desc;

-- The invoker view reads only leaderboard metrics, whose existing policy is
-- intentionally public. Explicit grants keep the Data API contract clear.
grant select on public.player_stats to anon, authenticated;
grant select on public.leaderboard_global to anon, authenticated;

create or replace function public.get_competition_player_names_secure(
  p_player_ids uuid[]
)
returns table (
  player_id uuid,
  display_name text
)
language sql
stable
security definer
set search_path = ''
as $function$
  select
    p.id,
    coalesce(nullif(btrim(p.display_name), ''), 'لاعب')
  from public.profiles as p
  where auth.uid() is not null
    and p.id = any(coalesce(p_player_ids, '{}'::uuid[]))
    and (
      p.id = auth.uid()
      or exists (
        select 1
        from public.friendships as f
        where f.status in ('pending', 'accepted')
          and (
            (f.requester_id = auth.uid() and f.addressee_id = p.id)
            or (f.addressee_id = auth.uid() and f.requester_id = p.id)
          )
      )
      or exists (
        select 1
        from public.player_challenges as c
        where c.status in ('pending', 'accepted', 'completed')
          and (
            (c.challenger_id = auth.uid() and c.opponent_id = p.id)
            or (c.opponent_id = auth.uid() and c.challenger_id = p.id)
          )
      )
      or exists (
        select 1
        from public.live_matches as m
        where
          (m.player_one = auth.uid() and m.player_two = p.id)
          or (m.player_two = auth.uid() and m.player_one = p.id)
      )
      or exists (
        select 1
        from public.player_event_scores as s
        join public.game_events as e on e.id = s.event_id
        where s.player_id = p.id
          and e.is_published = true
      )
      or exists (
        select 1
        from public.season_results as r
        join public.seasons as season on season.id = r.season_id
        where r.player_id = p.id
          and season.is_published = true
      )
      -- Global leaderboard participants have a public display name on the
      -- signed-in competition surface. Private profile fields remain hidden.
      or exists (
        select 1
        from public.player_stats as stats
        where stats.player_id = p.id
      )
    )
  order by p.id
  limit 500;
$function$;

revoke all on function public.get_competition_player_names_secure(uuid[])
  from public, anon;
grant execute on function public.get_competition_player_names_secure(uuid[])
  to authenticated;

-- These SECURITY DEFINER routines are invoked only by auth.users triggers.
-- They must not be directly exposed as callable PostgREST RPC endpoints.
revoke all on function public.on_user_created()
  from public, anon, authenticated;
revoke all on function public.on_lughz_user_created_stats()
  from public, anon, authenticated;
revoke all on function public.lughz_account_bootstrap_v1()
  from public, anon, authenticated;

comment on view public.leaderboard_global is
  'Public competition metrics only; profile names are resolved through get_competition_player_names_secure for authenticated players.';

commit;
