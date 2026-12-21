-- Run once per database, as commons_migrator, before the migrations.
--
-- Creates the login users the services connect with and puts each one inside
-- its group role. The group role holds the grants; a login user holds nothing
-- of its own, so changing what a service may do is one GRANT on the group.
--
-- Values arrive through the environment:
--   API_PASSWORD, WORKER_PASSWORD, FORUM_API_PASSWORD, FORUM_WORKER_PASSWORD

\set ON_ERROR_STOP on

\getenv api_password API_PASSWORD
\getenv worker_password WORKER_PASSWORD
\getenv forum_api_password FORUM_API_PASSWORD
\getenv forum_worker_password FORUM_WORKER_PASSWORD

SELECT 'CREATE ROLE commons_app NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_app')\gexec
SELECT 'CREATE ROLE commons_worker NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker')\gexec
SELECT 'CREATE ROLE forum_app NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_app')\gexec
SELECT 'CREATE ROLE forum_worker NOLOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_worker')\gexec

SELECT 'CREATE ROLE commons_api LOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_api')\gexec
SELECT 'CREATE ROLE commons_worker_login LOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker_login')\gexec
SELECT 'CREATE ROLE forum_api LOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_api')\gexec
SELECT 'CREATE ROLE forum_worker_login LOGIN'
 WHERE NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_worker_login')\gexec

ALTER ROLE commons_api          WITH LOGIN PASSWORD :'api_password';
ALTER ROLE commons_worker_login WITH LOGIN PASSWORD :'worker_password';
ALTER ROLE forum_api            WITH LOGIN PASSWORD :'forum_api_password';
ALTER ROLE forum_worker_login   WITH LOGIN PASSWORD :'forum_worker_password';

-- Membership. Re-running is harmless.
GRANT commons_app    TO commons_api;
GRANT commons_worker TO commons_worker_login;
GRANT forum_app      TO forum_api;
GRANT forum_worker   TO forum_worker_login;

-- Statement limits follow the login, not only the group: a role setting
-- applies to the role that is set, and a member does not inherit it.
ALTER ROLE commons_api          SET statement_timeout = '15s';
ALTER ROLE commons_worker_login SET statement_timeout = '120s';
ALTER ROLE forum_api            SET statement_timeout = '15s';
ALTER ROLE forum_worker_login   SET statement_timeout = '120s';
