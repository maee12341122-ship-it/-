-- LUGHZ 028 - align CMS game-type validation with the current catalogue.
-- The obsolete number_pattern, math_challenge, and sequence_challenge values
-- were removed by migration 014 and are not in the public.levels constraint.
-- Preserve the existing admin guard, validation, writes, audit, and grants.

begin;

do $migration$
declare
  v_definition text;
  v_old text := $old$
    'picture_word','letter_grid','proverb','crossword','treasure','password',
    'number_pattern','math_challenge','memory_match','visual_pattern','quick_choice',
    'logic_riddle','maze_path','odd_one_out','sequence_challenge','picture_logic',
    'connect_pairs','common_link','multi_select','sequence_order'
  $old$;
  v_new text := $new$
    'picture_word','letter_grid','proverb','crossword','treasure','password',
    'memory_match','visual_pattern','quick_choice','logic_riddle',
    'maze_path','odd_one_out','picture_logic','connect_pairs',
    'common_link','multi_select','sequence_order'
  $new$;
begin
  select pg_get_functiondef(
    'public.admin_upsert_level(text,integer,integer,text,integer,text,text,jsonb,text,text,integer,text[],text,text,boolean)'::regprocedure
  ) into v_definition;

  if position(v_new in v_definition) > 0 then
    null; -- Already aligned; this migration remains safe to reapply.
  elsif position(v_old in v_definition) > 0 then
    execute replace(v_definition, v_old, v_new);
  else
    raise exception 'admin_upsert_level definition differs from the expected LUGHZ CMS contract';
  end if;
end;
$migration$;

commit;
