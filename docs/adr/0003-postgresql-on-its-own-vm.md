# ADR 0003: PostgreSQL on its own VM in the private subnet

- Status: accepted
- Date: 2026-12-18

## Context

The database must be self-hosted PostgreSQL (RDS is forbidden). The options were a
StatefulSet with a PVC in k3s, or a separate VM. The k3s `local-path` volumes live on one
node's disk, so a StatefulSet pod cannot move to the other node during the node drill.

## Decision

- PostgreSQL 18 from the PGDG repository on a `t3.small` VM in the private subnet `db-a`
  (`10.221.20.10`). No public IP, no SSH, only SSM.
- Security group: 5432 and 9187 only from the k3s nodes' security group. NACL on the DB
  subnet: 5432 only from the app subnets.
- `pg_hba.conf`: `hostssl campus admin,app_rw,app_ro <app subnets> scram-sha-256`. Nothing else.
- Roles: `admin` owns the schema (DDL), `app_rw` gets only DML, `app_ro` only SELECT.
- Password policy in the DB: `passwordcheck.min_password_length = 14` (new in PostgreSQL 18;
  note `SHOW` prints `14B` because the GUC is in bytes). The symbol rule is not in
  `passwordcheck`, so `sync-db-passwords.sh` checks it before every `ALTER ROLE`.
- `log_min_error_statement = panic`: a rejected `ALTER ROLE ... PASSWORD` is never written to the log with the value.

## Consequences

- The node drill and rolling updates never touch the database.
- One VM is a single point of failure; backups (ADR 0004) are the recovery plan.
- OS patching of the VM is my job (unattended-upgrades is installed).
