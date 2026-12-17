-- PART B: pieces that every agent shares. Tested on Postgres 16.
-- Simplified, translated version of the schema that runs in production.
-- Constraints marked [sample] are stricter here than in production today.

create schema agents;
set search_path to agents;

-- 1. WHO THE AGENT IS ---------------------------------------------------------

-- Stable instructions. A change closes the current row and inserts a new one.
create table instruction_versions (
  id           bigint generated always as identity primary key,
  agent_name   text        not null,
  version      integer     not null,
  instructions text        not null,
  valid_from   timestamptz not null default now(),
  valid_until  timestamptz,
  unique (agent_name, version)                       -- [sample]
);
create unique index one_current_instruction          -- [sample]
  on instruction_versions (agent_name) where valid_until is null;

-- The contract of each capability: what it delivers, from what, within which limits.
create table capability_contracts (
  id             bigint generated always as identity primary key,
  agent_name     text        not null,
  capability     text        not null,
  version        integer     not null,
  contract       text        not null,
  criteria       jsonb       not null default '{}',
  autonomy_level text        not null default 'propose'
                 check (autonomy_level in ('propose', 'execute')),
  valid_from     timestamptz not null default now(),
  valid_until    timestamptz,
  unique (agent_name, capability, version)           -- [sample]
);
create unique index one_current_contract             -- [sample]
  on capability_contracts (agent_name, capability) where valid_until is null;

-- 2. WHAT THE AGENT DOES ------------------------------------------------------

-- One row per working session. The heartbeat says whether it is still alive.
create table sessions (
  id             bigint generated always as identity primary key,
  agent_name     text        not null,
  capability     text        not null,
  status         text        not null default 'running'
                 check (status in ('running', 'paused', 'success', 'error', 'aborted')),
  started_at     timestamptz not null default now(),
  heartbeat_at   timestamptz,
  ended_at       timestamptz,
  input_summary  text,
  output_summary text,
  work_item_id   bigint
);

-- The backlog. A session claims an item before working on it.
create table work_items (
  id                 bigint generated always as identity primary key,
  agent_name         text        not null,
  type               text        not null,
  payload            jsonb       not null default '{}',
  status             text        not null default 'pending'
                     check (status in ('pending', 'in_progress', 'done', 'cancelled')),
  priority           smallint    not null default 2,
  available_from     date        not null default current_date,
  claimed_by_session bigint      references sessions (id),
  claimed_at         timestamptz,
  times_postponed    smallint    not null default 0,
  created_at         timestamptz not null default now(),
  completed_at       timestamptz
);
alter table sessions
  add foreign key (work_item_id) references work_items (id);

-- 3. WHAT THE AGENT REMEMBERS -------------------------------------------------

-- Decisions taken by the human owner, with the context they were taken in.
create table decisions (
  id         bigint generated always as identity primary key,
  agent_name text        not null,
  capability text        not null,
  context    text,
  decision   text        not null,
  created_at timestamptz not null default now()
);

-- Confirmed mistakes, each one turned into a rule that is read at every start.
create table error_rules (
  id            bigint generated always as identity primary key,
  agent_name    text not null,
  session_id    bigint references sessions (id),
  error_date    date not null default current_date,
  error_type    text not null,
  what_happened text not null,
  detected_by   text not null check (detected_by in ('owner', 'agent')),
  rule          text not null,
  status        text not null default 'active'
                check (status in ('active', 'absorbed', 'discarded'))
);

-- 4. COORDINATION -------------------------------------------------------------

-- A running session counts as alive for 3 hours after its last heartbeat.
create view active_sessions as
select id as session_id, agent_name, capability, input_summary, work_item_id,
       coalesce(heartbeat_at, started_at) as last_heartbeat,
       coalesce(heartbeat_at, started_at) >= now() - interval '3 hours' as is_alive
from sessions
where status = 'running';

-- Atomic claim: true if this session now holds the item, false if a live one does.
create function claim_work_item(p_item bigint, p_session bigint) returns boolean
language plpgsql set search_path = agents, pg_temp as $$
declare ok boolean;
begin
  update work_items w
     set claimed_by_session = p_session, claimed_at = now(), status = 'in_progress'
   where w.id = p_item
     and w.status in ('pending', 'in_progress')
     and (w.claimed_by_session is null
          or w.claimed_by_session = p_session
          or not exists (select 1 from active_sessions s
                          where s.session_id = w.claimed_by_session and s.is_alive));
  ok := found;
  if ok then
    update sessions set work_item_id = p_item, heartbeat_at = now() where id = p_session;
  end if;
  return ok;
end $$;

-- Give the item back, finished or with the progress made so far.
create function release_work_item(p_item bigint, p_session bigint, p_done boolean,
                                  p_progress jsonb default null) returns boolean
language plpgsql set search_path = agents, pg_temp as $$
begin
  update work_items
     set status = case when p_done then 'done' else 'pending' end,
         completed_at = case when p_done then now() end,
         claimed_by_session = null, claimed_at = null,
         payload = case when p_progress is null then payload
                        else payload || jsonb_build_object('progress', p_progress) end
   where id = p_item and claimed_by_session = p_session;
  return found;
end $$;
