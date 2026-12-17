-- Assertions on the rules the architecture depends on. Run after the shared tables and the four teacher files.
set search_path to agents;

do $$
declare s1 bigint; s2 bigint; dead bigint; item bigint;
begin
  -- Only one current version of the instructions
  begin
    insert into instruction_versions (agent_name, version, instructions) values ('teacher_agent', 99, 'x');
    raise exception 'FAILED: two current instruction versions were accepted';
  exception when unique_violation then null; end;

  -- Only one current contract per capability
  begin
    insert into capability_contracts (agent_name, capability, version, contract)
    values ('teacher_agent', 'weekly_plan', 99, 'x');
    raise exception 'FAILED: two current contracts were accepted';
  exception when unique_violation then null; end;

  -- A plan starts as a proposal, on a Monday, once per week
  begin
    insert into weekly_plans (week_start, topics, rationale)
    values (date_trunc('week', current_date)::date + 15, '[]', 'x');
    raise exception 'FAILED: a plan that starts on a Tuesday was accepted';
  exception when check_violation then null; end;
  assert (select not approved from weekly_plans order by week_start desc limit 1),
    'a new plan must not be approved by default';

  -- Claims: a live session keeps the item, a dead one loses it
  insert into sessions (agent_name, capability, heartbeat_at) values ('t', 't', now()) returning id into s1;
  insert into sessions (agent_name, capability, heartbeat_at) values ('t', 't', now()) returning id into s2;
  insert into sessions (agent_name, capability, started_at, heartbeat_at)
    values ('t', 't', now() - interval '9 hours', now()) returning id into dead;
  insert into work_items (agent_name, type) values ('t', 't') returning id into item;
  assert claim_work_item(item, s1),            'first claim must succeed';
  assert not claim_work_item(item, s2),        'a live session must keep its item';
  assert not release_work_item(item, s2, true),'only the holder can release';
  assert release_work_item(item, s1, false, '{"step": 1}'), 'the holder can release';
  assert (select payload->'progress'->>'step' = '1' from work_items where id = item), 'progress is kept';
  assert claim_work_item(item, dead), 'claim by the third session';
  update sessions set heartbeat_at = now() - interval '4 hours' where id = dead;
  assert claim_work_item(item, s2), 'an item held by a dead session can be taken over';
  assert release_work_item(item, s2, true), 'finish';
  assert not claim_work_item(item, s1), 'a finished item cannot be claimed';

  -- Exam loop (designed): streaming is weak, data contracts is not
  assert (select array_agg(topic) = array['streaming'] from topics_to_reinforce), 'only streaming needs reinforcement';
  with e as (insert into exams (session_id, held_on) values (1, current_date) returning id)
  insert into exam_answers (exam_id, topic, question, result) select id, 'streaming', 'Retake', 'correct' from e;
  assert not exists (select 1 from topics_to_reinforce), 'a correct retake closes the gap';
end $$;

\echo 'All checks passed'
