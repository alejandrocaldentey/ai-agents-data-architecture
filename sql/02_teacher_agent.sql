-- PART A: the tables that only the teacher agent needs.
-- Simplified, translated version of the schema that runs in production.
-- Constraints marked [sample] are stricter here than in production today.

set search_path to agents;

-- Skills asked for in job postings. The real table also keeps source details.
create table market_signals (
  id          bigint generated always as identity primary key,
  observed_on date   not null,
  role        text   not null,
  skills      text[] not null default '{}'
);

-- One study plan per week. It is only a proposal until the learner approves it.
create table weekly_plans (
  id         bigint generated always as identity primary key,
  week_start date        not null unique
             check (extract(isodow from week_start) = 1),   -- [sample]
  topics     jsonb       not null,
  resources  jsonb,
  rationale  text        not null,
  approved   boolean     not null default false,
  created_at timestamptz not null default now()
);
