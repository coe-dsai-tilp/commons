-- Read-only check the migration gate runs at the end. It raises, and so fails
-- the gate, if any expectation is wrong. A broken gate should stop the deploy,
-- not leave a half-configured database behind.
--
-- Both stages run this file: the core stage after the core migrations and the
-- forum stage after the forum's. The roles are cluster-wide on the one RDS
-- instance, so the same checks hold in either database. Before this, the forum
-- stage created the forum logins and then verified nothing, so a forum login
-- that was missing or outside its group passed the gate and failed later on the
-- forum host instead.
--
-- Every problem goes into one list and is raised once, so a run reports all of
-- them instead of stopping at the first. The existence guards are there because
-- pg_has_role raises when either role is missing: without them a missing login
-- would replace the list with a Postgres error and hide the rest.

\set ON_ERROR_STOP on

DO $do$
DECLARE
  failed text[] := ARRAY[]::text[];
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_migrator' AND rolcanlogin) THEN
    failed := array_append(failed, 'commons_migrator is missing or cannot log in');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_app') THEN
    failed := array_append(failed, 'commons_app group is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker') THEN
    failed := array_append(failed, 'commons_worker group is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_app') THEN
    failed := array_append(failed, 'forum_app group is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_worker') THEN
    failed := array_append(failed, 'forum_worker group is missing');
  END IF;

  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_api' AND rolcanlogin) THEN
    failed := array_append(failed, 'commons_api login is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'commons_worker_login' AND rolcanlogin) THEN
    failed := array_append(failed, 'commons_worker_login login is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_api' AND rolcanlogin) THEN
    failed := array_append(failed, 'forum_api login is missing');
  END IF;
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'forum_worker_login' AND rolcanlogin) THEN
    failed := array_append(failed, 'forum_worker_login login is missing');
  END IF;

  -- Membership. One credential per service, each inside its own group only
  -- (docs/api-internal.md section 2).
  IF to_regrole('commons_api') IS NOT NULL AND to_regrole('commons_app') IS NOT NULL
     AND NOT pg_has_role('commons_api', 'commons_app', 'member') THEN
    failed := array_append(failed, 'commons_api is not a member of commons_app');
  END IF;
  IF to_regrole('commons_worker_login') IS NOT NULL AND to_regrole('commons_worker') IS NOT NULL
     AND NOT pg_has_role('commons_worker_login', 'commons_worker', 'member') THEN
    failed := array_append(failed, 'commons_worker_login is not a member of commons_worker');
  END IF;
  IF to_regrole('forum_api') IS NOT NULL AND to_regrole('forum_app') IS NOT NULL
     AND NOT pg_has_role('forum_api', 'forum_app', 'member') THEN
    failed := array_append(failed, 'forum_api is not a member of forum_app');
  END IF;
  IF to_regrole('forum_worker_login') IS NOT NULL AND to_regrole('forum_worker') IS NOT NULL
     AND NOT pg_has_role('forum_worker_login', 'forum_worker', 'member') THEN
    failed := array_append(failed, 'forum_worker_login is not a member of forum_worker');
  END IF;

  -- A login inside another service's group is the split coming apart: the forum
  -- would carry Core's grants, or Core the forum's.
  IF (to_regrole('forum_api') IS NOT NULL AND to_regrole('commons_app') IS NOT NULL
      AND pg_has_role('forum_api', 'commons_app', 'member'))
     OR (to_regrole('forum_worker_login') IS NOT NULL AND to_regrole('commons_worker') IS NOT NULL
      AND pg_has_role('forum_worker_login', 'commons_worker', 'member'))
     OR (to_regrole('commons_api') IS NOT NULL AND to_regrole('forum_app') IS NOT NULL
      AND pg_has_role('commons_api', 'forum_app', 'member'))
     OR (to_regrole('commons_worker_login') IS NOT NULL AND to_regrole('forum_worker') IS NOT NULL
      AND pg_has_role('commons_worker_login', 'forum_worker', 'member')) THEN
    failed := array_append(failed, 'a service login is a member of another service''s group');
  END IF;

  IF EXISTS (
      SELECT 1 FROM pg_roles
       WHERE rolname IN ('commons_app', 'commons_worker', 'commons_api', 'commons_worker_login',
                         'forum_app', 'forum_worker', 'forum_api', 'forum_worker_login')
         AND rolsuper) THEN
    failed := array_append(failed, 'a runtime role holds superuser');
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
