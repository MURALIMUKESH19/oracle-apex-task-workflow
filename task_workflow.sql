-- Oracle APEX task workflow demo | Oracle Database 19c+
-- Run once in a disposable schema using SQLcl/SQL Developer (Run Script).
-- Original synthetic example; AI-assisted portfolio sample. No company data.
set serveroutput on

create table demo_tasks (
  task_id number generated always as identity primary key,
  title varchar2(120) not null,
  status varchar2(15) default 'OPEN' not null
    check (status in ('OPEN','IN_PROGRESS','DONE','CANCELLED')),
  priority number(1) default 3 not null check (priority between 1 and 5),
  due_on date,
  row_version number default 0 not null check (row_version >= 0),
  created_at timestamp with time zone default systimestamp not null,
  updated_at timestamp with time zone default systimestamp not null
);

create table demo_task_events (
  event_id number generated always as identity primary key,
  task_id number not null references demo_tasks(task_id),
  old_status varchar2(15) not null,
  new_status varchar2(15) not null,
  changed_by varchar2(128) not null,
  changed_at timestamp with time zone default systimestamp not null
);
create index demo_task_events_ix on demo_task_events(task_id, event_id);

create or replace package demo_task_api authid definer as
  procedure transition(
    p_task_id in number,
    p_expected_version in number,
    p_new_status in varchar2
  );
end demo_task_api;
/
create or replace package body demo_task_api as
  procedure transition(
    p_task_id in number,
    p_expected_version in number,
    p_new_status in varchar2
  ) is
    l_current demo_tasks.status%type;
    l_version demo_tasks.row_version%type;
    l_target demo_tasks.status%type;
  begin
    if p_expected_version is null or p_new_status is null
       or length(trim(p_new_status)) > 15 then
      raise_application_error(-20001, 'Task version and valid status required.');
    end if;
    l_target := upper(trim(p_new_status));
    select status, row_version into l_current, l_version
    from demo_tasks where task_id = p_task_id for update;
    if l_version <> p_expected_version then
      raise_application_error(-20002, 'Task changed. Refresh before saving.');
    end if;
    if l_target is null or not (
      (l_current = 'OPEN' and l_target in ('IN_PROGRESS','CANCELLED'))
      or (l_current = 'IN_PROGRESS' and l_target in ('DONE','CANCELLED'))
    ) then
      raise_application_error(-20003, 'Invalid status transition.');
    end if;
    update demo_tasks set status = l_target, row_version = row_version + 1,
      updated_at = systimestamp where task_id = p_task_id;
    insert into demo_task_events(task_id, old_status, new_status, changed_by)
      values (p_task_id, l_current, l_target, sys_context('USERENV','SESSION_USER'));
    -- No COMMIT: caller controls transaction boundaries.
  exception
    when no_data_found then
      raise_application_error(-20004, 'Task not found.');
  end transition;
end demo_task_api;
/

create or replace view demo_task_dashboard_v as
select status, count(*) task_count,
       sum(case when due_on < trunc(sysdate)
                  and status in ('OPEN','IN_PROGRESS') then 1 else 0 end) overdue_count
from demo_tasks group by status;

-- Synthetic seed records
insert into demo_tasks(title, priority, due_on)
values ('Document sample workflow', 2, trunc(sysdate) + 3);
insert into demo_tasks(title, priority, due_on)
values ('Review demo report filters', 3, trunc(sysdate) - 1);
commit;

-- Smoke tests: one successful transition, stale-version rejection,
-- invalid transition rejection, and audit row verification.
-- Roll back test data changes; retain seed rows.
declare
  l_id number;
  l_version number;
  l_status varchar2(15);
  l_events number;
begin
  select min(task_id) into l_id from demo_tasks;
  select row_version into l_version from demo_tasks where task_id = l_id;
  savepoint before_test;
  demo_task_api.transition(l_id, l_version, 'IN_PROGRESS');
  select status, row_version into l_status, l_version
    from demo_tasks where task_id = l_id;
  if l_status <> 'IN_PROGRESS' or l_version <> 1 then
    raise_application_error(-20991, 'Unexpected task status or version.');
  end if;
  begin
    demo_task_api.transition(l_id, 0, 'DONE');
    raise_application_error(-20992, 'Stale update was accepted.');
  exception when others then
    if sqlcode <> -20002 then raise; end if;
  end;
  begin
    demo_task_api.transition(l_id, l_version, 'OPEN');
    raise_application_error(-20993, 'Invalid transition was accepted.');
  exception when others then
    if sqlcode <> -20003 then raise; end if;
  end;
  select count(*) into l_events from demo_task_events where task_id = l_id;
  if l_events <> 1 then
    raise_application_error(-20994, 'Unexpected audit count.');
  end if;
  rollback to before_test;
  dbms_output.put_line('PASS: workflow, concurrency and audit smoke tests');
exception when others then
  rollback;
  raise;
end;
/

select * from demo_task_dashboard_v order by status;

-- Optional APEX report source using application page binds, not string concatenation:
-- select task_id, title, status, priority, due_on, row_version
-- from demo_tasks where (:P10_STATUS is null or status = :P10_STATUS)
-- order by priority, due_on nulls last, task_id;
-- APEX server-side process: demo_task_api.transition(:P10_TASK_ID,
--   :P10_ROW_VERSION, :P10_NEW_STATUS);
-- Configure authentication and task-level server-side authorization before production use.
