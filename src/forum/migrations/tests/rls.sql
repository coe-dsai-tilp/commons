-- Row-level security and rule checks. Rolled back.
\set ON_ERROR_STOP on
BEGIN;
\o /dev/null

CREATE FUNCTION pg_temp.id(n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS
  $$ SELECT ('00000000-0000-0000-0000-000000000' || lpad(n::text, 3, '0'))::uuid $$;

-- Grants as the Core API would return them: {permission, scope_type, scope_id}.
CREATE FUNCTION pg_temp.g(perms text[], st text, sid uuid) RETURNS jsonb LANGUAGE sql AS
  $$ SELECT coalesce(jsonb_agg(jsonb_build_object('permission', p, 'scope_type', st, 'scope_id', sid)), '[]')
       FROM unnest(perms) p $$;

CREATE FUNCTION pg_temp.act(uid uuid, grants jsonb DEFAULT '[]') RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  RESET ROLE;
  PERFORM set_config('forum.user_id', coalesce(uid::text, ''), true);
  PERFORM set_config('forum.grants', grants::text, true);
  SET LOCAL ROLE forum_app;
END $$;

CREATE FUNCTION pg_temp.worker() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  RESET ROLE;
  PERFORM set_config('forum.user_id', '', true);
  PERFORM set_config('forum.grants', '[]', true);
  SET LOCAL ROLE forum_worker;
END $$;

CREATE FUNCTION pg_temp.owner() RETURNS void LANGUAGE plpgsql AS $$
BEGIN RESET ROLE; END $$;

-- How many rows a query returns, under the current role.
CREATE FUNCTION pg_temp.n(q text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE c bigint;
BEGIN EXECUTE 'SELECT count(*) FROM (' || q || ') x' INTO c; RETURN c; END $$;

-- How many rows a data-changing statement changed, under the current role.
CREATE FUNCTION pg_temp.rows(stmt text) RETURNS bigint LANGUAGE plpgsql AS $$
DECLARE c bigint;
BEGIN EXECUTE stmt; GET DIAGNOSTICS c = ROW_COUNT; RETURN c; END $$;

CREATE FUNCTION pg_temp.eq(label text, got bigint, want bigint) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF got IS DISTINCT FROM want THEN
    RAISE EXCEPTION '%: got %, want %', label, got, want;
  END IF;
END $$;

CREATE FUNCTION pg_temp.refused(stmt text, code text DEFAULT '23514') RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE stmt;
  EXCEPTION WHEN OTHERS THEN
    IF SQLSTATE = code THEN RETURN; END IF;
    RAISE EXCEPTION 'refused with % (%) but wanted %: %', SQLSTATE, SQLERRM, code, stmt;
  END;
  RAISE EXCEPTION 'accepted but should be refused: %', stmt;
END $$;

-- People. Run R1 (id 101) is in course 111 and org 121. Run R2 (102) is in
-- course 112 and org 122.
-- 1, 2 learners of R1. 3 learner of R2. 4 forum moderator of R1. 5 author of R1.
-- 6 course moderator of R1. 7 grievance officer (platform). 8 platform admin.
-- 9 forum moderator of R2.
CREATE FUNCTION pg_temp.learner(n int, run int, course int, org int) RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['post.read', 'post.create', 'content.read'], 'run', pg_temp.id(run)) $$;
CREATE FUNCTION pg_temp.mod1() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['post.read', 'post.moderate', 'report.handle'], 'run', pg_temp.id(101)) $$;
CREATE FUNCTION pg_temp.mod2() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['post.read', 'post.moderate', 'report.handle'], 'run', pg_temp.id(102)) $$;
CREATE FUNCTION pg_temp.author1() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['post.read', 'run.write', 'note.read', 'note.write'], 'run', pg_temp.id(101)) $$;
CREATE FUNCTION pg_temp.cmod1() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['post.read', 'run.write', 'run.approve', 'note.read', 'note.write'], 'run', pg_temp.id(101)) $$;
CREATE FUNCTION pg_temp.officer() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['grievance.handle'], 'platform', NULL) $$;
CREATE FUNCTION pg_temp.admin() RETURNS jsonb LANGUAGE sql AS $$
  SELECT pg_temp.g(ARRAY['user.suspend', 'note.read', 'note.write'], 'platform', NULL) $$;

SELECT pg_temp.eq('the app role does not own the tables',
  (SELECT count(*) FROM pg_tables WHERE schemaname = 'public' AND tableowner IN ('forum_app', 'forum_worker')), 0);
SELECT pg_temp.eq('the app role does not bypass row-level security',
  (SELECT count(*) FROM pg_roles WHERE rolname IN ('forum_app', 'forum_worker') AND (rolbypassrls OR rolsuper)), 0);
SELECT pg_temp.eq('row-level security is on',
  (SELECT count(*) FROM pg_class WHERE relname IN ('thread', 'reply', 'attachment', 'thread_event', 'outbox', 'forum_user')
     AND relrowsecurity), 6);

-- No context: nothing is seen, nothing is written.
SELECT pg_temp.act(NULL);
SELECT pg_temp.eq('no user sees threads', pg_temp.n('SELECT 1 FROM thread'), 0);
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body)
  VALUES ('grievance', NULL, NULL, NULL, '00000000-0000-0000-0000-000000000001', 't', 'b')$q$, '42501');

-- Discussions.
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
INSERT INTO thread (id, type, run_id, course_id, org_id, author_id, title, body) VALUES
  (pg_temp.id(201), 'discussion', pg_temp.id(101), pg_temp.id(111), pg_temp.id(121), pg_temp.id(1), 'Week 2', 'A question');
SELECT pg_temp.eq('author sees own discussion', pg_temp.n('SELECT 1 FROM thread'), 1);
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body)
  VALUES ('discussion', '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000112',
          '00000000-0000-0000-0000-000000000122', '00000000-0000-0000-0000-000000000001', 't', 'b')$q$, '42501');
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body)
  VALUES ('discussion', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000111',
          '00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000002', 't', 'b')$q$, '42501');
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('a run member sees it', pg_temp.n('SELECT 1 FROM thread'), 1);
INSERT INTO reply (thread_id, author_id, body) VALUES (pg_temp.id(201), pg_temp.id(2), 'An answer');
SELECT pg_temp.act(pg_temp.id(3), pg_temp.learner(3, 102, 112, 122));
SELECT pg_temp.eq('a member of another run does not', pg_temp.n('SELECT 1 FROM thread'), 0);
SELECT pg_temp.eq('nor the replies', pg_temp.n('SELECT 1 FROM reply'), 0);
SELECT pg_temp.refused($q$INSERT INTO reply (thread_id, author_id, body)
  VALUES ('00000000-0000-0000-0000-000000000201', '00000000-0000-0000-0000-000000000003', 'x')$q$, '42501');

-- A learner cannot moderate. A moderator can.
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('a learner cannot hide a thread',
  pg_temp.rows($q$UPDATE thread SET status = 'hidden' WHERE id = '00000000-0000-0000-0000-000000000201'$q$), 0);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
UPDATE thread SET status = 'hidden' WHERE id = pg_temp.id(201);
SELECT pg_temp.eq('a moderator still sees it', pg_temp.n('SELECT 1 FROM thread'), 1);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('a hidden thread leaves the run', pg_temp.n('SELECT 1 FROM thread'), 0);
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
SELECT pg_temp.eq('its author still sees it', pg_temp.n('SELECT 1 FROM thread'), 1);
SELECT pg_temp.act(pg_temp.id(9), pg_temp.mod2());
SELECT pg_temp.eq('a moderator of another run does not', pg_temp.n('SELECT 1 FROM thread'), 0);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
UPDATE thread SET status = 'open' WHERE id = pg_temp.id(201);
SELECT pg_temp.refused($q$UPDATE thread SET status = 'resolved' WHERE id = '00000000-0000-0000-0000-000000000201'$q$);
SELECT pg_temp.refused($q$UPDATE thread SET run_id = '00000000-0000-0000-0000-000000000102'
  WHERE id = '00000000-0000-0000-0000-000000000201'$q$);

-- Report on a post.
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
INSERT INTO thread (id, type, run_id, course_id, org_id, author_id, title, body, target_thread_id) VALUES
  (pg_temp.id(202), 'post_report', pg_temp.id(101), pg_temp.id(111), pg_temp.id(121), pg_temp.id(2),
   'Abuse', 'It is abusive', pg_temp.id(201));
SELECT pg_temp.eq('the reporter sees the report', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'post_report'$q$), 1);
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
SELECT pg_temp.eq('the poster does not see the report', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'post_report'$q$), 0);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
SELECT pg_temp.eq('a moderator sees the report', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'post_report'$q$), 1);
SELECT pg_temp.act(pg_temp.id(9), pg_temp.mod2());
SELECT pg_temp.eq('another run moderator does not', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'post_report'$q$), 0);
SELECT pg_temp.act(pg_temp.id(3), pg_temp.learner(3, 102, 112, 122));
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body, target_thread_id)
  VALUES ('post_report', '00000000-0000-0000-0000-000000000102', '00000000-0000-0000-0000-000000000112',
          '00000000-0000-0000-0000-000000000122', '00000000-0000-0000-0000-000000000003', 't', 'b',
          '00000000-0000-0000-0000-000000000201')$q$);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body)
  VALUES ('post_report', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000111',
          '00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000002', 't', 'b')$q$);

-- The handler resolves it. A resolution is required.
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
UPDATE thread SET status = 'in_progress', assignee_id = pg_temp.id(4) WHERE id = pg_temp.id(202);
SELECT pg_temp.eq('acknowledged', pg_temp.n($q$SELECT 1 FROM thread WHERE id = pg_temp.id(202) AND acknowledged_at IS NOT NULL$q$), 1);
SELECT pg_temp.refused($q$UPDATE thread SET status = 'resolved' WHERE id = '00000000-0000-0000-0000-000000000202'$q$);
SELECT pg_temp.refused($q$UPDATE thread SET status = 'locked' WHERE id = '00000000-0000-0000-0000-000000000202'$q$);
UPDATE thread SET status = 'resolved', resolution = 'Post removed' WHERE id = pg_temp.id(202);
SELECT pg_temp.eq('closed with a time', pg_temp.n($q$SELECT 1 FROM thread WHERE id = pg_temp.id(202) AND closed_at IS NOT NULL AND resolved_by = pg_temp.id(4)$q$), 1);
SELECT pg_temp.eq('the history has four rows', pg_temp.n($q$SELECT 1 FROM thread_event WHERE thread_id = pg_temp.id(202)$q$), 4);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('the reporter does not see the history', pg_temp.n($q$SELECT 1 FROM thread_event$q$), 0);
SELECT pg_temp.refused($q$INSERT INTO thread_event (thread_id, action) VALUES ('00000000-0000-0000-0000-000000000202', 'create')$q$, '42501');
SELECT pg_temp.refused($q$INSERT INTO reply (thread_id, author_id, body)
  VALUES ('00000000-0000-0000-0000-000000000202', '00000000-0000-0000-0000-000000000002', 'late')$q$, '42501');

-- Content problem report: the reporter and the authors, not the moderators.
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
INSERT INTO thread (id, type, run_id, course_id, org_id, author_id, title, body, subject_type, subject_ref) VALUES
  (pg_temp.id(203), 'content_report', pg_temp.id(101), pg_temp.id(111), pg_temp.id(121), pg_temp.id(1),
   'No captions', 'Video 3 has no captions', 'item', 'a3f-0b2-07');
SELECT pg_temp.act(pg_temp.id(5), pg_temp.author1());
SELECT pg_temp.eq('an author sees it', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'content_report'$q$), 1);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
SELECT pg_temp.eq('a forum moderator does not', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'content_report'$q$), 0);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('another learner does not', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'content_report'$q$), 0);

-- Grievance: complainant and officer. An internal reply stays internal.
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
INSERT INTO thread (id, type, author_id, title, body) VALUES
  (pg_temp.id(204), 'grievance', pg_temp.id(2), 'Wrong name on certificate', 'Details with personal data');
SELECT pg_temp.eq('the complainant sees it', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'grievance'$q$), 1);
SELECT pg_temp.eq('deadlines are set', pg_temp.n($q$SELECT 1 FROM thread WHERE id = pg_temp.id(204)
  AND ack_due_at > created_at AND due_at > ack_due_at AND ref LIKE 'GRV-%'$q$), 1);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
SELECT pg_temp.eq('a moderator does not see it', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'grievance'$q$), 0);
SELECT pg_temp.act(pg_temp.id(7), pg_temp.officer());
SELECT pg_temp.eq('the officer sees it', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'grievance'$q$), 1);
INSERT INTO reply (thread_id, author_id, body, internal) VALUES
  (pg_temp.id(204), pg_temp.id(7), 'Public answer', false),
  (pg_temp.id(204), pg_temp.id(7), 'Note to self', true);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.eq('the complainant sees the public reply only', pg_temp.n('SELECT 1 FROM reply WHERE thread_id = pg_temp.id(204)'), 1);
SELECT pg_temp.refused($q$INSERT INTO reply (thread_id, author_id, body, internal)
  VALUES ('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000002', 'x', true)$q$, '42501');
SELECT pg_temp.refused($q$UPDATE thread SET body = 'changed' WHERE id = '00000000-0000-0000-0000-000000000204'$q$);
SELECT pg_temp.refused($q$UPDATE thread SET status = 'resolved', resolution = 'self' WHERE id = '00000000-0000-0000-0000-000000000204'$q$);
UPDATE thread SET status = 'withdrawn' WHERE id = pg_temp.id(204);
SELECT pg_temp.eq('the complainant may withdraw', pg_temp.n($q$SELECT 1 FROM thread WHERE id = pg_temp.id(204) AND status = 'withdrawn'$q$), 1);

-- Internal notes: staff only, by audience. Not the learner who is the subject.
SELECT pg_temp.act(pg_temp.id(6), pg_temp.cmod1());
INSERT INTO thread (id, type, run_id, course_id, org_id, author_id, title, body, audience, subject_type, subject_ref) VALUES
  (pg_temp.id(205), 'staff_note', pg_temp.id(101), pg_temp.id(111), pg_temp.id(121), pg_temp.id(6),
   'Why removed', 'Repeated abuse', 'moderators', 'enrolment', 'e1'),
  (pg_temp.id(206), 'staff_note', pg_temp.id(101), pg_temp.id(111), pg_temp.id(121), pg_temp.id(6),
   'Fix week 3', 'Please fix', 'authors', 'run', 'a3f-0b2');
SELECT pg_temp.eq('a course moderator sees both notes', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'staff_note'$q$), 2);
SELECT pg_temp.act(pg_temp.id(5), pg_temp.author1());
SELECT pg_temp.eq('an author sees the authors note only', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'staff_note'$q$), 1);
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body, audience)
  VALUES ('staff_note', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000111',
          '00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000005', 't', 'b', 'moderators')$q$, '42501');
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
SELECT pg_temp.eq('a learner sees no notes', pg_temp.n($q$SELECT 1 FROM thread WHERE type = 'staff_note'$q$), 0);
SELECT pg_temp.refused($q$INSERT INTO thread (type, run_id, course_id, org_id, author_id, title, body, audience)
  VALUES ('staff_note', '00000000-0000-0000-0000-000000000101', '00000000-0000-0000-0000-000000000111',
          '00000000-0000-0000-0000-000000000121', '00000000-0000-0000-0000-000000000001', 't', 'b', 'authors')$q$, '42501');
SELECT pg_temp.refused($q$INSERT INTO thread (type, author_id, title, body) VALUES
  ('staff_note', '00000000-0000-0000-0000-000000000001', 't', 'b')$q$, '42501');
SELECT pg_temp.act(pg_temp.id(8), pg_temp.admin());
INSERT INTO thread (type, author_id, title, body, audience, subject_type, subject_ref) VALUES
  ('staff_note', pg_temp.id(8), 'Identity case', 'Name corrected', 'admins', 'user', 'u1');
SELECT pg_temp.eq('an admin note exists for admins', pg_temp.n($q$SELECT 1 FROM thread WHERE audience = 'admins'$q$), 1);
SELECT pg_temp.act(pg_temp.id(6), pg_temp.cmod1());
SELECT pg_temp.eq('a course moderator does not see it', pg_temp.n($q$SELECT 1 FROM thread WHERE audience = 'admins'$q$), 0);

-- A note is a record: even its author cannot edit it.
SELECT pg_temp.act(pg_temp.id(6), pg_temp.cmod1());
SELECT pg_temp.refused($q$UPDATE thread SET body = 'changed' WHERE id = '00000000-0000-0000-0000-000000000205'$q$);
-- A discussion's author edits it while it is open.
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
UPDATE thread SET body = 'A better question' WHERE id = pg_temp.id(201);
SELECT pg_temp.eq('an edit is marked', pg_temp.n($q$SELECT 1 FROM thread WHERE id = pg_temp.id(201) AND edited_at IS NOT NULL$q$), 1);
SELECT pg_temp.act(pg_temp.id(4), pg_temp.mod1());
SELECT pg_temp.refused($q$UPDATE thread SET body = 'moderator edit' WHERE id = '00000000-0000-0000-0000-000000000201'$q$);

-- Attachments follow their thread. Names follow the caller.
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
INSERT INTO attachment (thread_id, uploaded_by, name, content_type, size_bytes, storage_key, sha256) VALUES
  (pg_temp.id(204), pg_temp.id(2), 'scan.pdf', 'application/pdf', 100, 'k1', repeat('a', 64));
SELECT pg_temp.refused($q$INSERT INTO attachment (thread_id, uploaded_by, name, content_type, size_bytes, storage_key, sha256)
  VALUES ('00000000-0000-0000-0000-000000000204', '00000000-0000-0000-0000-000000000001', 'x', 'text/plain', 1, 'k2', repeat('a', 64))$q$, '42501');
SELECT pg_temp.act(pg_temp.id(1), pg_temp.learner(1, 101, 111, 121));
SELECT pg_temp.eq('others do not see it', pg_temp.n('SELECT 1 FROM attachment'), 0);
SELECT pg_temp.act(pg_temp.id(7), pg_temp.officer());
SELECT pg_temp.eq('the officer does', pg_temp.n('SELECT 1 FROM attachment'), 1);
SELECT pg_temp.refused($q$UPDATE attachment SET scan_status = 'clean'$q$, '42501');
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
INSERT INTO forum_user (user_id, display_name) VALUES (pg_temp.id(2), 'Quiet Otter');
SELECT pg_temp.refused($q$INSERT INTO forum_user (user_id, display_name)
  VALUES ('00000000-0000-0000-0000-000000000001', 'Someone else')$q$, '42501');
SELECT pg_temp.eq('names are readable', pg_temp.n('SELECT 1 FROM forum_user'), 1);
SELECT pg_temp.refused($q$SELECT * FROM outbox$q$, '42501');

-- The worker sees everything, writes the outbox, and cleans up.
SELECT pg_temp.worker();
SELECT pg_temp.eq('the worker sees every thread', pg_temp.n('SELECT 1 FROM thread'), 7);
SELECT pg_temp.eq('the outbox has rows', (pg_temp.n('SELECT 1 FROM outbox') > 0)::int, 1);
SELECT pg_temp.refused($q$DELETE FROM thread$q$, '42501');
SELECT pg_temp.refused($q$UPDATE thread_event SET action = 'create'$q$, '42501');
UPDATE attachment SET scan_status = 'clean';
SELECT pg_temp.refused($q$UPDATE attachment SET name = 'other'$q$, '42501');
SELECT forum_anonymise_user(pg_temp.id(2));
SELECT pg_temp.eq('an erased user is renamed',
  pg_temp.n($q$SELECT 1 FROM forum_user WHERE user_id = pg_temp.id(2) AND display_name = 'Deleted user' AND erased_at IS NOT NULL$q$), 1);
SELECT pg_temp.owner();
UPDATE thread_type SET retention_days = 1 WHERE type = 'grievance';
UPDATE thread SET closed_at = now() - interval '2 days' WHERE id = pg_temp.id(204);
SELECT pg_temp.worker();
SELECT pg_temp.eq('cleanup deletes one thread', forum_cleanup_expired(), 1);
SELECT pg_temp.eq('its replies and files go too',
  pg_temp.n('SELECT 1 FROM reply WHERE thread_id = pg_temp.id(204) UNION ALL SELECT 1 FROM attachment'), 0);
SELECT pg_temp.eq('its file is queued for removal',
  pg_temp.n($q$SELECT 1 FROM outbox WHERE kind = 'attachment.purge' AND payload->>'storage_key' = 'k1'$q$), 1);
SELECT pg_temp.act(pg_temp.id(2), pg_temp.learner(2, 101, 111, 121));
SELECT pg_temp.refused($q$SELECT forum_cleanup_expired()$q$, '42501');

ROLLBACK;
\echo forum rls checks passed
