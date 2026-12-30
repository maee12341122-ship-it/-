-- Balance the LUGHZ Championship world across the same beginner-to-hard
-- journey used by the other worlds. Stable IDs, stage numbers, answers,
-- payloads, player progress, rewards and live-managed CMS rows are untouched.
begin;

update public.levels as level
set difficulty = case
  when level.level_number <= 10 then 1
  when level.level_number <= 20 then 2
  when level.level_number <= 30 then 3
  when level.level_number <= 40 then 4
  else 5
end
where level.world_id = 16
  and level.level_number between 1 and 50
  and level.is_published = true
  and coalesce(level.is_live_managed, false) = false
  and level.difficulty is distinct from case
    when level.level_number <= 10 then 1
    when level.level_number <= 20 then 2
    when level.level_number <= 30 then 3
    when level.level_number <= 40 then 4
    else 5
  end;

commit;
