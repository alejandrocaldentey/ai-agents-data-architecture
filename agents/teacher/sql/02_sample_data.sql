-- Invented data. Every instruction, signal, decision and error below is fictional.
-- Dates are relative to today so the 30-day window always has rows.
set search_path to agents;

insert into instruction_versions (agent_name, version, instructions, valid_from, valid_until) values
  ('teacher_agent', 1, 'Prepare a study plan every week.', now() - interval '60 days', now() - interval '20 days'),
  ('teacher_agent', 2, 'Prepare one study plan per week. Cite the signal behind each topic. Never approve your own plan.', now() - interval '20 days', null);

insert into capability_contracts (agent_name, capability, version, contract, criteria, autonomy_level) values
  ('teacher_agent', 'weekly_plan', 1,
   'DELIVERS one plan per week. READS market_signals of the last 30 days. QUALITY every topic cites a signal. LIMITS read-only on market_signals; approved stays false until the learner says yes.',
   '{"window_days": 30, "max_topics": 3}', 'propose'),
  ('teacher_agent', 'practical_case', 1,
   'DELIVERS one advance per session on a public case. QUALITY tests green before publishing. LIMITS architecture decisions are signed by the learner.',
   '{"max_items_per_session": 1}', 'propose');

insert into market_signals (observed_on, role, skills)
select current_date - d, r, s from (values
  (2,  'Data Engineer',      array['sql','python','streaming']),
  (4,  'Data Architect',     array['sql','data contracts','governance']),
  (6,  'Analytics Engineer', array['sql','dbt']),
  (9,  'Data Engineer',      array['sql','python','dbt']),
  (12, 'Data Architect',     array['data contracts','governance','streaming']),
  (15, 'Platform Engineer',  array['python','streaming']),
  (21, 'Data Engineer',      array['sql','data contracts']),
  (27, 'Analytics Engineer', array['sql','dbt','data contracts']),
  (45, 'Data Engineer',      array['sql','hadoop'])
) as v(d, r, s);

insert into sessions (agent_name, capability, status, started_at, heartbeat_at, ended_at, input_summary, output_summary) values
  ('teacher_agent', 'weekly_plan', 'success', now() - interval '8 days', now() - interval '8 days',
   now() - interval '8 days' + interval '40 minutes', 'Plan for last week', 'Plan approved with one change'),
  ('teacher_agent', 'practical_case', 'running', now() - interval '30 minutes', now() - interval '5 minutes',
   null, 'Build the streaming case', null),
  ('teacher_agent', 'practical_case', 'running', now() - interval '9 hours', now() - interval '8 hours',
   null, 'Session left open by mistake', null);

insert into work_items (agent_name, type, payload, priority) values
  ('teacher_agent', 'practical_case', '{"title": "Streaming ingestion with late events"}', 1),
  ('teacher_agent', 'practical_case', '{"title": "Data contract that blocks a bad release"}', 2);

insert into weekly_plans (week_start, topics, resources, rationale, approved) values
  (date_trunc('week', current_date)::date - 7,
   '[{"order": 1, "topic": "data contracts", "minutes": 45, "origin": "market_signal", "deliverable": "One contract with a failing test"},
     {"order": 2, "topic": "streaming", "minutes": 45, "origin": "market_signal", "deliverable": "Explain late events out loud"}]',
   '[{"topic": 1, "type": "practice", "minutes": 45}]',
   'SQL leads but the learner already masters it. Data contracts appear in 4 of 8 postings of the last 30 days; streaming in 3 of 8.', true);

insert into decisions (agent_name, capability, context, decision) values
  ('teacher_agent', 'weekly_plan', 'Plan review', 'Two topics per week, not three. Depth before breadth.');

insert into error_rules (agent_name, session_id, error_type, what_happened, detected_by, rule) values
  ('teacher_agent', 1, 'evidence_not_checked', 'A topic cited a percentage that counted postings older than 30 days.',
   'owner', 'Recount the signal with the 30-day filter before writing a percentage in the rationale.');
