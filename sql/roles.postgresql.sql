-- Least-privilege roles for the campus database. Run as the postgres superuser
-- by the DB VM bootstrap (idempotent). Passwords are NOT here: they are set from
-- SSM Parameter Store by /usr/local/bin/sync-db-passwords.sh.
--   admin   owns the database and the tables: DDL (migrations)
--   app_rw  the app: SELECT, INSERT, UPDATE, DELETE on the app tables only
--   app_ro  Grafana and reports: SELECT only
\set ON_ERROR_STOP on
SET password_encryption = 'scram-sha-256';

SELECT 'CREATE ROLE admin LOGIN' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'admin') \gexec
SELECT 'CREATE ROLE app_rw LOGIN CONNECTION LIMIT 50' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_rw') \gexec
SELECT 'CREATE ROLE app_ro LOGIN CONNECTION LIMIT 10' WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_ro') \gexec
ALTER ROLE admin  NOSUPERUSER NOCREATEDB NOCREATEROLE;
ALTER ROLE app_rw NOSUPERUSER NOCREATEDB NOCREATEROLE;
ALTER ROLE app_ro NOSUPERUSER NOCREATEDB NOCREATEROLE;

SELECT 'CREATE DATABASE campus OWNER admin' WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'campus') \gexec

\connect campus
SET password_encryption = 'scram-sha-256';

REVOKE ALL ON DATABASE campus FROM PUBLIC;
GRANT CONNECT ON DATABASE campus TO app_rw, app_ro;

-- Only admin may create objects in the schema.
ALTER SCHEMA public OWNER TO admin;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT USAGE ON SCHEMA public TO app_rw, app_ro;

-- Tables are created as admin, so admin owns them (owners can DROP, app_rw cannot).
SET ROLE admin;
\ir schema.postgresql.sql
RESET ROLE;

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO app_rw;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO app_ro;
-- Tables admin creates later get the same grants.
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_rw;
ALTER DEFAULT PRIVILEGES FOR ROLE admin IN SCHEMA public GRANT SELECT ON TABLES TO app_ro;
