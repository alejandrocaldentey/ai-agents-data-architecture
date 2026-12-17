-- DESIGNED, NOT IN PRODUCTION. This is the next step of the architecture.
-- Today an exam leaves one line of free text. With these two tables and one view,
-- each answer becomes data and the weak topics feed the following plan.
-- Run it after the shared tables and 01 to 03.
set search_path to agents;

create table exams (
  id             bigint generated always as identity primary key,
  session_id     bigint not null references sessions (id),
  weekly_plan_id bigint references weekly_plans (id),
  held_on        date   not null default current_date
);

create table exam_answers (
  id       bigint generated always as identity primary key,
  exam_id  bigint not null references exams (id),
  topic    text   not null,
  question text   not null,
  result   text   not null check (result in ('correct', 'partial', 'incorrect')),
  gap      text,
  check (result = 'correct' or gap is not null)   -- a wrong answer must say what was missing
);

-- A topic needs reinforcement while any answer of its latest exam is not correct.
create view topics_to_reinforce as
with latest as (
  select a.*, dense_rank() over (partition by a.topic order by e.held_on desc, e.id desc) as recency
  from exam_answers a join exams e on e.id = a.exam_id)
select topic, count(*) as open_gaps, string_agg(gap, '; ' order by id) as gaps
from latest
where recency = 1 and result <> 'correct'
group by topic;

-- Invented exam on last week's plan.
insert into exams (session_id, weekly_plan_id, held_on) values (1, 1, current_date - 1);
insert into exam_answers (exam_id, topic, question, result, gap) values
  (1, 'data contracts', 'Who owns the contract, the producer or the consumer?', 'correct', null),
  (1, 'data contracts', 'What happens when a column is renamed?',               'correct', null),
  (1, 'streaming',      'What is a watermark?',                                 'partial', 'Defined it, could not say what happens to later events'),
  (1, 'streaming',      'When is a daily batch the better choice?',             'incorrect', 'No cost argument');

\echo 'Topics the next plan must reinforce'
select * from topics_to_reinforce;

\echo 'Next plan: the exam gap goes first, and it still needs approval'
insert into weekly_plans (week_start, topics, rationale)
select date_trunc('week', current_date)::date + 7,
       jsonb_agg(jsonb_build_object('order', n, 'topic', topic, 'origin', 'exam_gap', 'why', gaps)),
       'Reinforces ' || string_agg(topic, ', ') || ' after the last exam.'
from (select row_number() over (order by open_gaps desc, topic) as n, * from topics_to_reinforce) t
returning week_start, jsonb_pretty(topics) as topics, approved;
