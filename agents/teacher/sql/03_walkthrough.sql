-- One week of the cycle in seven steps. Run it after the shared tables, 01 and 02.
set search_path to agents;

\echo '1. Start: read who I am, my contract and my active error rules'
select 'instructions' as source, version, instructions as content
  from instruction_versions where agent_name = 'teacher_agent' and valid_until is null
union all
select 'contract: ' || capability, version, contract
  from capability_contracts where agent_name = 'teacher_agent' and valid_until is null
union all
select 'error rule', null, rule
  from error_rules where agent_name = 'teacher_agent' and status = 'active';

\echo '2. Open a session and see which others are alive'
insert into sessions (agent_name, capability, heartbeat_at, input_summary)
values ('teacher_agent', 'weekly_plan', now(), 'Plan for this week')
returning id as my_session \gset
select session_id, input_summary, is_alive from active_sessions
 where session_id <> :my_session order by session_id;

\echo '3. Market signals: what the last 30 days ask for'
with recent as (
  select * from market_signals where observed_on >= current_date - 30)
select skill, count(*) as postings,
       round(100.0 * count(*) / (select count(*) from recent)) as pct
  from recent, unnest(skills) as skill
 group by skill order by postings desc, skill;

\echo '4. Propose the plan: it is saved as not approved'
insert into weekly_plans (week_start, topics, rationale)
values (date_trunc('week', current_date)::date,
        '[{"order": 1, "topic": "data contracts", "minutes": 60, "origin": "market_signal"}]',
        'SQL leads but the learner already masters it. Data contracts appear in 4 of 8 postings of the last 30 days.')
returning week_start, approved;

\echo '5. The learner says yes, and the decision is recorded'
update weekly_plans set approved = true
 where week_start = date_trunc('week', current_date)::date
returning week_start, approved;
insert into decisions (agent_name, capability, context, decision)
values ('teacher_agent', 'weekly_plan', 'Plan for this week', 'Approved as proposed.');

\echo '6. Practical case: session 2 holds item 1, so this session cannot take it'
select claim_work_item(1, 2)           as session_2_claims,
       claim_work_item(1, :my_session) as my_session_claims;
select release_work_item(1, 2, false, '{"note": "ingestion done, late events pending"}') as session_2_releases;
select claim_work_item(1, :my_session) as my_session_claims_now;
select release_work_item(1, :my_session, true) as finished;

\echo '7. Close the session'
update sessions set status = 'success', ended_at = now(), output_summary = 'Plan approved; case finished'
 where id = :my_session returning id, status, output_summary;
