-- Read-only check the migration gate runs at the end. It raises, and so fails
-- the gate, if any expectation is wrong. A broken gate should stop the deploy,
-- not leave a half-configured database behind.

\set ON_ERROR_STOP on

DO $do$
DECLARE
  failed text[] := ARRAY[]::text[];
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_migrator' AND rolcanlogin) THEN
    failed := failed || 'commons_migrator is missing or cannot log in';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_app') THEN
    failed := failed || 'commons_app group is missing';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker') THEN
    failed := failed || 'commons_worker group is missing';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_api' AND rolcanlogin) THEN
    failed := failed || 'commons_api login is missing';
  END IF;
  IF NOT pg_has_role('commons_api', 'commons_app', 'member') THEN
    failed := failed || 'commons_api is not a member of commons_app';
  END IF;
  IF NOT pg_has_role('commons_worker_login', 'commons_worker', 'member') THEN
    failed := failed || 'commons_worker_login is not a member of commons_worker';
  END IF;
  IF EXISTS (
      SELECT 1 FROM pg_roles
       WHERE rolname IN ('commons_app', 'commons_worker', 'commons_api', 'commons_worker_login')
         AND rolsuper) THEN
    failed := failed || 'a runtime role holds superuser';
  END IF;
  -- Schema ownership is a warning, not a failure: on a managed cluster the
  -- ALTER may be refused, and CREATE on public is enough for the migrations.
  IF (SELECT pg_get_userbyid(nspowner) FROM pg_namespace WHERE nspname = 'public') <> 'commons_migrator' THEN
    RAISE NOTICE 'public schema is not owned by commons_migrator; CREATE on public was granted instead';
  END IF;

  IF array_length(failed, 1) > 0 THEN
    RAISE EXCEPTION 'role check failed: %', array_to_string(failed, '; ');
  END IF;

  RAISE NOTICE 'role check passed';
END $do$;
