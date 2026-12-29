# Oracle APEX Task Workflow
> A compact demonstration of reliable task-state management, designed for an Oracle APEX frontend.

**Oracle Database 19c+ · SQL · PL/SQL · APEX integration guide**

## Overview
This independent portfolio example shows how a simple application can enforce business rules in the database, rather than trusting the browser. All records are synthetic. The example is AI-assisted, provided for review and learning, and is not employer code.

## What the project demonstrates

| Concern | Implementation |
| :--- | :--- |
| Data integrity | Identity keys, check constraints and foreign keys |
| Workflow | PL/SQL package with allowed status transitions |
| Concurrent editing | Row locking and expected-version validation |
| Traceability | Status history with database session identity and timestamps |
| Reporting | Aggregated dashboard view and sample APEX filter query |
| Verification | Smoke-test block with assertions and rollback |

## State transitions

```mermaid
flowchart LR
  OPEN --> IN_PROGRESS
  OPEN --> CANCELLED
  IN_PROGRESS --> DONE
  IN_PROGRESS --> CANCELLED
```

Terminal states are not reopened by this sample. Refresh after a stale-version error.

## Run locally

1. Use a **new disposable Oracle schema** with CREATE TABLE, VIEW and PROCEDURE privileges; do not run against a production schema.
2. Open [task_workflow.sql](task_workflow.sql) in SQL Developer and use Run Script, or run it with SQLcl.
3. The script creates the tables, package, reporting view and two synthetic records.
4. The smoke test expects one valid transition and rejects stale and invalid transitions. It rolls back its workflow mutations.

Expected output: `PASS: workflow, concurrency and audit smoke tests`.

**Verification status:** Source and README published; live compilation and execution on Oracle have not yet been verified. Review and run the script before using it in an application.

## Integrate with Oracle APEX

1. Create an APEX page containing an interactive report backed by the task query in the SQL file.
2. Add status filtering and a detail form with task ID, current version and desired status.
3. Submit a server-side process calling `demo_task_api.transition` with page item bind variables.
4. Refresh the version and report after save; present validation messages rather than raw errors.
5. Configure authentication, session-state protection and task-level server-side authorization; this is a single-schema demonstration, not a multi-user authorization system.

## Security notes

- No credentials, connection strings, production identifiers or private records are included.
- Bind parameters and static SQL avoid concatenated user input.
- The session user is recorded by the demo; an actual APEX deployment should record authenticated application identity from a trusted server-side context.
- The caller owns commit/rollback; verify transaction handling and privileges for deployment.

## Author
[Murali SR](https://github.com/MURALIMUKESH19) — Oracle APEX developer portfolio.
