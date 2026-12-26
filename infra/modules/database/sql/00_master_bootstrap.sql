-- Run once per database, as the RDS master user, before the migrations.
--
-- The master user is not a service login: it exists to create the migration
-- role and hand over what that role needs. After this file has run, only the
-- migration gate uses it.
--
-- Values arrive through the environment, never on the command line:
--   MIGRATOR_PASSWORD, CORE_DATABASE, FORUM_DATABASE, CREATE_FORUM
--
-- psql 14 or later is required for \getenv.

\set ON_ERROR_STOP on

\getenv migrator_password MIGRATOR_PASSWORD
\getenv core_db CORE_DATABASE
\getenv forum_db FORUM_DATABASE
\getenv create_forum CREATE_FORUM

-- commons_migrator owns the schema and is the only role that runs DDL. It is
-- created outside a migration because creating a role needs rights a migration
-- does not have.
SELECT format('CREATE ROLE commons_migrator LOGIN PASSWORD %L', :'migrator_password')
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_migrator')\gexec

ALTER ROLE commons_migrator WITH LOGIN PASSWORD :'migrator_password';

-- dbmate creates the runtime group roles when they are missing, so it needs
-- CREATEROLE. Where the grant is refused, the roles are created below anyway.
DO $do$
BEGIN
  IF NOT (SELECT rolcreaterole FROM pg_roles WHERE rolname = 'commons_migrator') THEN
    ALTER ROLE commons_migrator CREATEROLE;
  END IF;
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'CREATEROLE not granted to commons_migrator; the group roles are created by this script instead';
END $do$;

SELECT 'CREATE ROLE commons_app NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_app')\gexec
SELECT 'CREATE ROLE commons_worker NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker')\gexec
SELECT 'CREATE ROLE forum_app NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_app')\gexec
SELECT 'CREATE ROLE forum_worker NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_worker')\gexec

-- Postgres 16 and later require ADMIN OPTION to hand a role on, and the gate
-- hands these four to the service logins as commons_migrator. Without it the
-- service logins stage fails with "permission denied to grant role
-- commons_app". A grant that is already there is left as it is.
GRANT commons_app    TO commons_migrator WITH ADMIN OPTION;
GRANT commons_worker TO commons_migrator WITH ADMIN OPTION;
GRANT forum_app      TO commons_migrator WITH ADMIN OPTION;
GRANT forum_worker   TO commons_migrator WITH ADMIN OPTION;

-- Migrations create their objects in public, as the schema owner.
GRANT CREATE ON SCHEMA public TO commons_migrator;

DO $do$
BEGIN
  ALTER SCHEMA public OWNER TO commons_migrator;
EXCEPTION WHEN insufficient_privilege THEN
  RAISE NOTICE 'public schema ownership left unchanged; CREATE on public was granted instead';
END $do$;

-- The forum's database: its own database, its own roles, no shared table.
SELECT format('CREATE DATABASE %I OWNER commons_migrator', :'forum_db')
 WHERE :'create_forum' = 'true'
   AND NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = :'forum_db')\gexec

-- Ownership of the databases themselves, not only of the schema. Creating an
-- extension needs the database owner, and dbmate up fails with "must be owner
-- of database commons" without it. Both databases, whichever one this run is
-- connected to; ALTER DATABASE cannot run inside a transaction or a function,
-- so it goes through \gexec. A database that does not exist yet is skipped.
SELECT format('ALTER DATABASE %I OWNER TO commons_migrator', :'core_db')
 WHERE :'core_db' <> ''
   AND EXISTS (SELECT 1 FROM pg_database WHERE datname = :'core_db')\gexec
SELECT format('ALTER DATABASE %I OWNER TO commons_migrator', :'forum_db')
 WHERE :'forum_db' <> ''
   AND EXISTS (SELECT 1 FROM pg_database WHERE datname = :'forum_db')\gexec

-- Nothing else. Tables come from the migrations.
