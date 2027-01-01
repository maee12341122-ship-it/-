-- LUGHZ 015 - shorten the normal-play wrong-attempt cooldown.
-- The original migration 013 may already be applied in production; this additive
-- replacement updates only the server-side cooldown rule and preserves all rows.
begin;

create or replace function private.lughz_register_wrong_attempt(p_player_id uuid,p_level_id text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare v_state jsonb; v_row public.player_level_attempts%rowtype;
begin
  v_state:=private.lughz_get_attempt_state(p_player_id,p_level_id);
  if coalesce((v_state->>'locked')::boolean,false) then
    return v_state||jsonb_build_object('ok',false,'code','attempts_locked');
  end if;
  update public.player_level_attempts
     set wrong_attempts=least(2,wrong_attempts+1),
         total_wrong_attempts=total_wrong_attempts+1,
         locked_until=case when wrong_attempts+1>=2 then now()+interval '10 seconds' else null end,
         updated_at=now()
   where player_id=p_player_id and level_id=p_level_id returning * into v_row;
  return jsonb_build_object('ok',false,
    'code',case when v_row.locked_until is not null then 'attempts_locked' else 'wrong_answer' end,
    'wrong_attempts',v_row.wrong_attempts,
    'attempts_remaining',greatest(0,2-v_row.wrong_attempts),
    'total_wrong_attempts',v_row.total_wrong_attempts,
    'locked',v_row.locked_until is not null and v_row.locked_until>now(),
    'locked_until',v_row.locked_until,
    'remaining_seconds',case when v_row.locked_until is null then 0
      else greatest(1,ceil(extract(epoch from(v_row.locked_until-now())))::integer) end);
end;
$$;
revoke all on function private.lughz_register_wrong_attempt(uuid,text) from public, anon, authenticated;

commit;
