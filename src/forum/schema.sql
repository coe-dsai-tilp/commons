\restrict dbmate

-- Dumped from database version 18.7
-- Dumped by pg_dump version 18.7

SET statement_timeout = 0;
SET lock_timeout = 0;
SET idle_in_transaction_session_timeout = 0;
SET transaction_timeout = 0;
SET client_encoding = 'UTF8';
SET standard_conforming_strings = on;
SELECT pg_catalog.set_config('search_path', '', false);
SET check_function_bodies = false;
SET xmloption = content;
SET client_min_messages = warning;
SET row_security = off;

--
-- Name: forbid_change(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forbid_change() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  RAISE EXCEPTION '% is append-only', TG_TABLE_NAME USING ERRCODE = '23514';
END $$;


--
-- Name: forum_anonymise_user(uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_anonymise_user(p_user uuid) RETURNS void
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
  INSERT INTO forum_user (user_id, display_name, erased_at)
    VALUES (p_user, 'Deleted user', now())
  ON CONFLICT (user_id) DO UPDATE SET display_name = 'Deleted user', erased_at = now();
END $$;


--
-- Name: forum_can_create(text, text, uuid, uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_can_create(p_type text, p_audience text, p_run uuid, p_course uuid, p_org uuid) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT forum_uid() IS NOT NULL AND coalesce(CASE p_type
    WHEN 'discussion'     THEN forum_has('post.create', p_run, p_course, p_org)
    WHEN 'post_report'    THEN forum_has('post.read', p_run, p_course, p_org)
    WHEN 'content_report' THEN forum_has('content.read', p_run, p_course, p_org)
    WHEN 'grievance'      THEN true
    WHEN 'staff_note'     THEN forum_has('note.write', p_run, p_course, p_org)
      AND forum_is_handler(p_type, p_audience, p_run, p_course, p_org)
    ELSE false END, false)
$$;


--
-- Name: forum_can_reply(text, text, text, uuid, uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_can_reply(p_type text, p_audience text, p_status text, p_run uuid, p_course uuid, p_org uuid) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT forum_uid() IS NOT NULL AND p_status IN ('open', 'in_progress') AND coalesce(CASE p_type
    WHEN 'discussion' THEN forum_has('post.create', p_run, p_course, p_org)
                        OR forum_has('post.moderate', p_run, p_course, p_org)
    WHEN 'staff_note' THEN forum_has('note.write', p_run, p_course, p_org)
                       AND forum_is_handler(p_type, p_audience, p_run, p_course, p_org)
    ELSE true END, false)
$$;


--
-- Name: forum_cleanup_expired(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_cleanup_expired() RETURNS integer
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
DECLARE
  n int;
BEGIN
  PERFORM set_config('forum.cleanup', 'on', true);
  CREATE TEMP TABLE expired ON COMMIT DROP AS
    SELECT t.id FROM thread t JOIN thread_type ty ON ty.type = t.type
     WHERE ty.retention_days IS NOT NULL AND t.closed_at IS NOT NULL
       AND t.closed_at < now() - make_interval(days => ty.retention_days);
  INSERT INTO outbox (kind, thread_id, payload)
    SELECT 'attachment.purge', a.thread_id, jsonb_build_object('storage_key', a.storage_key)
      FROM attachment a WHERE a.thread_id IN (SELECT id FROM expired);
  DELETE FROM thread WHERE id IN (SELECT id FROM expired);
  GET DIAGNOSTICS n = ROW_COUNT;
  DROP TABLE expired;
  DELETE FROM outbox WHERE sent_at IS NOT NULL AND sent_at < now() - interval '30 days';
  RETURN n;
END $$;


--
-- Name: forum_has(text, uuid, uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_has(p_perm text, p_run uuid, p_course uuid, p_org uuid) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT EXISTS (
    SELECT 1
      FROM jsonb_to_recordset(
             coalesce(nullif(current_setting('forum.grants', true), '')::jsonb, '[]'::jsonb)
           ) AS g(permission text, scope_type text, scope_id uuid)
     WHERE g.permission = p_perm
       AND (g.scope_type = 'platform'
         OR (g.scope_type = 'run'    AND g.scope_id = p_run)
         OR (g.scope_type = 'course' AND g.scope_id = p_course)
         OR (g.scope_type = 'org'    AND g.scope_id = p_org)))
$$;


--
-- Name: forum_is_handler(text, text, uuid, uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_is_handler(p_type text, p_audience text, p_run uuid, p_course uuid, p_org uuid) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT coalesce(CASE p_type
    WHEN 'discussion'     THEN forum_has('post.moderate', p_run, p_course, p_org)
    WHEN 'post_report'    THEN forum_has('report.handle', p_run, p_course, p_org)
    WHEN 'content_report' THEN forum_has('run.write', p_run, p_course, p_org)
    WHEN 'grievance'      THEN forum_has('grievance.handle', p_run, p_course, p_org)
    WHEN 'staff_note'     THEN forum_has('note.read', p_run, p_course, p_org)
      AND CASE p_audience
            WHEN 'authors'    THEN true
            WHEN 'moderators' THEN forum_has('run.approve', p_run, p_course, p_org)
            WHEN 'admins'     THEN forum_has('user.suspend', p_run, p_course, p_org)
            ELSE false END
    ELSE false END, false)
$$;


--
-- Name: forum_is_worker(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_is_worker() RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT pg_has_role(current_user, 'forum_worker', 'member')
$$;


--
-- Name: forum_thread_visible(text, text, text, uuid, uuid[], uuid, uuid, uuid); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_thread_visible(p_type text, p_audience text, p_status text, p_author uuid, p_participants uuid[], p_run uuid, p_course uuid, p_org uuid) RETURNS boolean
    LANGUAGE sql STABLE
    AS $$
  SELECT forum_uid() IS NOT NULL AND CASE
    WHEN p_type = 'staff_note' THEN forum_is_handler(p_type, p_audience, p_run, p_course, p_org)
    WHEN forum_is_handler(p_type, p_audience, p_run, p_course, p_org) THEN true
    WHEN p_author = forum_uid() OR forum_uid() = ANY (p_participants) THEN true
    WHEN p_type = 'discussion' THEN
      p_status IN ('open', 'locked') AND forum_has('post.read', p_run, p_course, p_org)
    ELSE false END
$$;


--
-- Name: forum_uid(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.forum_uid() RETURNS uuid
    LANGUAGE sql STABLE
    AS $$
  SELECT nullif(current_setting('forum.user_id', true), '')::uuid
$$;


--
-- Name: reply_after_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reply_after_insert() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
  UPDATE thread SET last_activity_at = now() WHERE id = NEW.thread_id;
  IF NOT NEW.internal THEN
    INSERT INTO outbox (kind, thread_id, payload)
      VALUES ('thread.reply', NEW.thread_id, jsonb_build_object('reply_id', NEW.id, 'by', NEW.author_id));
  END IF;
  RETURN NEW;
END $$;


--
-- Name: reply_before_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.reply_before_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  th record;
BEGIN
  IF NEW.thread_id IS DISTINCT FROM OLD.thread_id OR NEW.author_id IS DISTINCT FROM OLD.author_id
     OR NEW.internal IS DISTINCT FROM OLD.internal OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'a reply has a fixed field' USING ERRCODE = '23514';
  END IF;
  IF OLD.status = 'removed' AND NEW.status IS DISTINCT FROM OLD.status THEN
    RAISE EXCEPTION 'a removed reply stays removed' USING ERRCODE = '23514';
  END IF;
  IF NEW.body IS DISTINCT FROM OLD.body THEN
    SELECT type, status INTO th FROM thread WHERE id = OLD.thread_id;
    IF NEW.author_id IS DISTINCT FROM forum_uid() OR th.type <> 'discussion'
       OR th.status <> 'open' OR OLD.status <> 'visible' THEN
      RAISE EXCEPTION 'this reply can no longer be edited' USING ERRCODE = '23514';
    END IF;
    NEW.edited_at := now();
  END IF;
  RETURN NEW;
END $$;


--
-- Name: set_updated_at(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.set_updated_at() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
BEGIN
  NEW.updated_at := now();
  RETURN NEW;
END $$;


--
-- Name: thread_after_write(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.thread_after_write() RETURNS trigger
    LANGUAGE plpgsql SECURITY DEFINER
    SET search_path TO 'public', 'pg_temp'
    AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO thread_event (thread_id, actor_id, action, detail)
      VALUES (NEW.id, forum_uid(), 'create', jsonb_build_object('type', NEW.type));
    INSERT INTO outbox (kind, thread_id, payload)
      VALUES ('thread.created', NEW.id, jsonb_build_object('ref', NEW.ref, 'type', NEW.type));
    RETURN NEW;
  END IF;
  IF NEW.status IS DISTINCT FROM OLD.status THEN
    INSERT INTO thread_event (thread_id, actor_id, action, detail)
      VALUES (NEW.id, forum_uid(), 'status', jsonb_build_object('from', OLD.status, 'to', NEW.status));
    INSERT INTO outbox (kind, thread_id, payload)
      VALUES ('thread.status', NEW.id, jsonb_build_object('ref', NEW.ref, 'from', OLD.status, 'to', NEW.status));
  END IF;
  IF NEW.assignee_id IS DISTINCT FROM OLD.assignee_id THEN
    INSERT INTO thread_event (thread_id, actor_id, action, detail)
      VALUES (NEW.id, forum_uid(), 'assign', jsonb_build_object('from', OLD.assignee_id, 'to', NEW.assignee_id));
    INSERT INTO outbox (kind, thread_id, payload)
      VALUES ('thread.assigned', NEW.id, jsonb_build_object('ref', NEW.ref, 'to', NEW.assignee_id));
  END IF;
  IF NEW.participants IS DISTINCT FROM OLD.participants THEN
    INSERT INTO thread_event (thread_id, actor_id, action, detail)
      VALUES (NEW.id, forum_uid(), 'participants', jsonb_build_object('to', NEW.participants));
  END IF;
  RETURN NEW;
END $$;


--
-- Name: thread_before_insert(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.thread_before_insert() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  t thread_type%ROWTYPE;
  other record;
BEGIN
  SELECT * INTO t FROM thread_type WHERE type = NEW.type;
  IF t.run_required AND (NEW.run_id IS NULL) THEN
    RAISE EXCEPTION 'a % needs a run', NEW.type USING ERRCODE = '23514';
  END IF;
  IF NOT (NEW.status = 'open') THEN
    RAISE EXCEPTION 'a new thread is open' USING ERRCODE = '23514';
  END IF;
  IF NOT ('open' = ANY (t.statuses)) THEN
    RAISE EXCEPTION 'type % has no open status', NEW.type USING ERRCODE = '23514';
  END IF;
  -- The reported post must be visible to the reporter (the select below runs
  -- under row-level security) and must be in the same run.
  IF NEW.type = 'post_report' THEN
    IF NEW.target_thread_id IS NOT NULL THEN
      SELECT run_id, type INTO other FROM thread WHERE id = NEW.target_thread_id;
    ELSE
      SELECT th.run_id, th.type INTO other
        FROM reply r JOIN thread th ON th.id = r.thread_id WHERE r.id = NEW.target_reply_id;
    END IF;
    IF other.run_id IS NULL OR other.type <> 'discussion' OR other.run_id IS DISTINCT FROM NEW.run_id THEN
      RAISE EXCEPTION 'the reported post is not in this run' USING ERRCODE = '23514';
    END IF;
  END IF;
  NEW.ref := t.ref_prefix || '-' || to_char(now(), 'YYYY') || '-'
             || lpad(nextval('thread_ref_seq')::text, 6, '0');
  IF t.ack_hours IS NOT NULL THEN NEW.ack_due_at := now() + make_interval(hours => t.ack_hours); END IF;
  IF t.due_days  IS NOT NULL THEN NEW.due_at     := now() + make_interval(days  => t.due_days);  END IF;
  NEW.last_activity_at := now();
  RETURN NEW;
END $$;


--
-- Name: thread_before_update(); Type: FUNCTION; Schema: public; Owner: -
--

CREATE FUNCTION public.thread_before_update() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
DECLARE
  t thread_type%ROWTYPE;
  handler boolean;
  terminal text[] := ARRAY['resolved', 'dismissed', 'withdrawn', 'removed', 'closed'];
BEGIN
  IF NEW.ref IS DISTINCT FROM OLD.ref OR NEW.type IS DISTINCT FROM OLD.type
     OR NEW.run_id IS DISTINCT FROM OLD.run_id OR NEW.course_id IS DISTINCT FROM OLD.course_id
     OR NEW.org_id IS DISTINCT FROM OLD.org_id OR NEW.author_id IS DISTINCT FROM OLD.author_id
     OR NEW.audience IS DISTINCT FROM OLD.audience
     OR NEW.subject_type IS DISTINCT FROM OLD.subject_type OR NEW.subject_ref IS DISTINCT FROM OLD.subject_ref
     OR NEW.target_thread_id IS DISTINCT FROM OLD.target_thread_id
     OR NEW.target_reply_id IS DISTINCT FROM OLD.target_reply_id
     OR NEW.created_at IS DISTINCT FROM OLD.created_at THEN
    RAISE EXCEPTION 'thread % has a fixed field', OLD.ref USING ERRCODE = '23514';
  END IF;

  SELECT * INTO t FROM thread_type WHERE type = OLD.type;
  handler := forum_is_worker()
    OR forum_is_handler(OLD.type, OLD.audience, OLD.run_id, OLD.course_id, OLD.org_id);

  IF NEW.status IS DISTINCT FROM OLD.status THEN
    IF NOT (NEW.status = ANY (t.statuses)) THEN
      RAISE EXCEPTION 'type % has no status %', OLD.type, NEW.status USING ERRCODE = '23514';
    END IF;
    IF OLD.status = 'removed' THEN
      RAISE EXCEPTION 'a removed thread stays removed' USING ERRCODE = '23514';
    END IF;
    IF NEW.status = ANY (terminal) THEN
      NEW.closed_at := now();
      IF NEW.status IN ('resolved', 'dismissed') THEN
        NEW.resolved_at := now();
        NEW.resolved_by := forum_uid();
      END IF;
    ELSE
      NEW.closed_at := NULL;
    END IF;
    IF OLD.status = 'open' AND NEW.status <> 'open' AND NEW.acknowledged_at IS NULL AND handler THEN
      NEW.acknowledged_at := now();
    END IF;
  END IF;

  IF NOT handler THEN
    -- The author of a thread may withdraw a report or a grievance, and may
    -- edit an open discussion. Nothing else.
    IF NEW.status IS DISTINCT FROM OLD.status
       AND NOT (NEW.status = 'withdrawn' AND OLD.type NOT IN ('discussion', 'staff_note')
                AND OLD.status IN ('open', 'in_progress')) THEN
      RAISE EXCEPTION 'only a handler may change the status' USING ERRCODE = '23514';
    END IF;
    IF NEW.assignee_id IS DISTINCT FROM OLD.assignee_id OR NEW.participants IS DISTINCT FROM OLD.participants
       OR NEW.resolution IS DISTINCT FROM OLD.resolution OR NEW.due_at IS DISTINCT FROM OLD.due_at
       OR NEW.ack_due_at IS DISTINCT FROM OLD.ack_due_at THEN
      RAISE EXCEPTION 'only a handler may change this' USING ERRCODE = '23514';
    END IF;
  END IF;

  -- Only the author edits the text, and only of an open discussion. A report,
  -- a grievance and a note are records.
  IF NEW.title IS DISTINCT FROM OLD.title OR NEW.body IS DISTINCT FROM OLD.body THEN
    IF NOT (OLD.type = 'discussion' AND OLD.status = 'open' AND OLD.author_id = forum_uid()) THEN
      RAISE EXCEPTION 'this thread can no longer be edited' USING ERRCODE = '23514';
    END IF;
    NEW.edited_at := now();
  END IF;
  RETURN NEW;
END $$;


SET default_tablespace = '';

SET default_table_access_method = heap;

--
-- Name: attachment; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.attachment (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    thread_id uuid NOT NULL,
    reply_id uuid,
    uploaded_by uuid NOT NULL,
    name text NOT NULL,
    content_type text NOT NULL,
    size_bytes bigint NOT NULL,
    storage_key text NOT NULL,
    sha256 text NOT NULL,
    scan_status text DEFAULT 'pending'::text NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT attachment_name_check CHECK (((char_length(name) >= 1) AND (char_length(name) <= 255))),
    CONSTRAINT attachment_scan_status_check CHECK ((scan_status = ANY (ARRAY['pending'::text, 'clean'::text, 'blocked'::text]))),
    CONSTRAINT attachment_sha256_check CHECK ((sha256 ~ '^[0-9a-f]{64}$'::text)),
    CONSTRAINT attachment_size_bytes_check CHECK ((size_bytes > 0))
);


--
-- Name: forum_user; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.forum_user (
    user_id uuid NOT NULL,
    display_name text NOT NULL,
    erased_at timestamp with time zone,
    synced_at timestamp with time zone DEFAULT now() NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT forum_user_display_name_check CHECK (((char_length(display_name) >= 1) AND (char_length(display_name) <= 64)))
);


--
-- Name: outbox; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.outbox (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    kind text NOT NULL,
    thread_id uuid,
    payload jsonb DEFAULT '{}'::jsonb NOT NULL,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    sent_at timestamp with time zone,
    CONSTRAINT outbox_kind_check CHECK ((kind = ANY (ARRAY['thread.created'::text, 'thread.status'::text, 'thread.reply'::text, 'thread.assigned'::text, 'attachment.purge'::text])))
);


--
-- Name: reply; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.reply (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    thread_id uuid NOT NULL,
    author_id uuid NOT NULL,
    internal boolean DEFAULT false NOT NULL,
    status text DEFAULT 'visible'::text NOT NULL,
    body text NOT NULL,
    edited_at timestamp with time zone,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT reply_body_check CHECK (((char_length(body) >= 1) AND (char_length(body) <= 10000))),
    CONSTRAINT reply_status_check CHECK ((status = ANY (ARRAY['visible'::text, 'hidden'::text, 'removed'::text])))
);


--
-- Name: schema_migrations; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.schema_migrations (
    version character varying NOT NULL
);


--
-- Name: thread; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.thread (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    ref text NOT NULL,
    type text NOT NULL,
    run_id uuid,
    course_id uuid,
    org_id uuid,
    subject_type text,
    subject_ref text,
    target_thread_id uuid,
    target_reply_id uuid,
    audience text,
    author_id uuid NOT NULL,
    participants uuid[] DEFAULT '{}'::uuid[] NOT NULL,
    title text NOT NULL,
    body text NOT NULL,
    status text DEFAULT 'open'::text NOT NULL,
    assignee_id uuid,
    ack_due_at timestamp with time zone,
    due_at timestamp with time zone,
    acknowledged_at timestamp with time zone,
    resolution text,
    resolved_by uuid,
    resolved_at timestamp with time zone,
    closed_at timestamp with time zone,
    edited_at timestamp with time zone,
    last_activity_at timestamp with time zone DEFAULT now() NOT NULL,
    search tsvector GENERATED ALWAYS AS (to_tsvector('simple'::regconfig, ((title || ' '::text) || body))) STORED,
    created_at timestamp with time zone DEFAULT now() NOT NULL,
    updated_at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT thread_audience CHECK (((type = 'staff_note'::text) = (audience IS NOT NULL))),
    CONSTRAINT thread_audience_check CHECK ((audience = ANY (ARRAY['authors'::text, 'moderators'::text, 'admins'::text]))),
    CONSTRAINT thread_body_check CHECK (((char_length(body) >= 1) AND (char_length(body) <= 10000))),
    CONSTRAINT thread_closed CHECK (((status = ANY (ARRAY['resolved'::text, 'dismissed'::text, 'withdrawn'::text, 'removed'::text, 'closed'::text])) = (closed_at IS NOT NULL))),
    CONSTRAINT thread_participants_check CHECK ((cardinality(participants) <= 10)),
    CONSTRAINT thread_resolution CHECK (((status <> ALL (ARRAY['resolved'::text, 'dismissed'::text])) OR (resolution IS NOT NULL))),
    CONSTRAINT thread_resolution_check CHECK (((char_length(resolution) >= 1) AND (char_length(resolution) <= 10000))),
    CONSTRAINT thread_scope CHECK (((run_id IS NULL) OR ((course_id IS NOT NULL) AND (org_id IS NOT NULL)))),
    CONSTRAINT thread_status_check CHECK ((status = ANY (ARRAY['open'::text, 'in_progress'::text, 'resolved'::text, 'dismissed'::text, 'withdrawn'::text, 'locked'::text, 'hidden'::text, 'removed'::text, 'closed'::text]))),
    CONSTRAINT thread_subject CHECK (((subject_type IS NULL) = (subject_ref IS NULL))),
    CONSTRAINT thread_subject_ref_check CHECK (((char_length(subject_ref) >= 1) AND (char_length(subject_ref) <= 100))),
    CONSTRAINT thread_subject_type_check CHECK ((subject_type = ANY (ARRAY['run'::text, 'item'::text, 'course'::text, 'user'::text, 'enrolment'::text]))),
    CONSTRAINT thread_target CHECK ((((type = 'post_report'::text) AND (num_nonnulls(target_thread_id, target_reply_id) = 1)) OR ((type <> 'post_report'::text) AND (num_nonnulls(target_thread_id, target_reply_id) = 0)))),
    CONSTRAINT thread_title_check CHECK (((char_length(title) >= 1) AND (char_length(title) <= 200)))
);


--
-- Name: thread_event; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.thread_event (
    id uuid DEFAULT gen_random_uuid() NOT NULL,
    thread_id uuid NOT NULL,
    actor_id uuid,
    action text NOT NULL,
    detail jsonb DEFAULT '{}'::jsonb NOT NULL,
    at timestamp with time zone DEFAULT now() NOT NULL,
    CONSTRAINT thread_event_action_check CHECK ((action = ANY (ARRAY['create'::text, 'status'::text, 'assign'::text, 'participants'::text])))
);


--
-- Name: thread_ref_seq; Type: SEQUENCE; Schema: public; Owner: -
--

CREATE SEQUENCE public.thread_ref_seq
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;


--
-- Name: thread_type; Type: TABLE; Schema: public; Owner: -
--

CREATE TABLE public.thread_type (
    type text NOT NULL,
    title text NOT NULL,
    ref_prefix text NOT NULL,
    run_required boolean NOT NULL,
    visibility text DEFAULT 'private'::text NOT NULL,
    statuses text[] NOT NULL,
    ack_hours integer,
    due_days integer,
    retention_days integer,
    CONSTRAINT thread_type_ack_hours_check CHECK ((ack_hours > 0)),
    CONSTRAINT thread_type_due_days_check CHECK ((due_days > 0)),
    CONSTRAINT thread_type_ref_prefix_check CHECK ((ref_prefix ~ '^[A-Z]{2,5}$'::text)),
    CONSTRAINT thread_type_retention_days_check CHECK ((retention_days > 0)),
    CONSTRAINT thread_type_statuses_check CHECK ((statuses <> '{}'::text[])),
    CONSTRAINT thread_type_type_check CHECK ((type ~ '^[a-z][a-z_]*$'::text)),
    CONSTRAINT thread_type_visibility_check CHECK ((visibility = ANY (ARRAY['private'::text, 'run_members'::text])))
);


--
-- Name: attachment attachment_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attachment
    ADD CONSTRAINT attachment_pkey PRIMARY KEY (id);


--
-- Name: attachment attachment_storage_key_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attachment
    ADD CONSTRAINT attachment_storage_key_key UNIQUE (storage_key);


--
-- Name: forum_user forum_user_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.forum_user
    ADD CONSTRAINT forum_user_pkey PRIMARY KEY (user_id);


--
-- Name: outbox outbox_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.outbox
    ADD CONSTRAINT outbox_pkey PRIMARY KEY (id);


--
-- Name: reply reply_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reply
    ADD CONSTRAINT reply_pkey PRIMARY KEY (id);


--
-- Name: schema_migrations schema_migrations_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.schema_migrations
    ADD CONSTRAINT schema_migrations_pkey PRIMARY KEY (version);


--
-- Name: thread_event thread_event_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_event
    ADD CONSTRAINT thread_event_pkey PRIMARY KEY (id);


--
-- Name: thread thread_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread
    ADD CONSTRAINT thread_pkey PRIMARY KEY (id);


--
-- Name: thread thread_ref_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread
    ADD CONSTRAINT thread_ref_key UNIQUE (ref);


--
-- Name: thread_type thread_type_pkey; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_type
    ADD CONSTRAINT thread_type_pkey PRIMARY KEY (type);


--
-- Name: thread_type thread_type_ref_prefix_key; Type: CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_type
    ADD CONSTRAINT thread_type_ref_prefix_key UNIQUE (ref_prefix);


--
-- Name: attachment_reply_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX attachment_reply_idx ON public.attachment USING btree (reply_id) WHERE (reply_id IS NOT NULL);


--
-- Name: attachment_thread_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX attachment_thread_idx ON public.attachment USING btree (thread_id);


--
-- Name: outbox_pending_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX outbox_pending_idx ON public.outbox USING btree (created_at) WHERE (sent_at IS NULL);


--
-- Name: reply_author_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX reply_author_idx ON public.reply USING btree (author_id);


--
-- Name: reply_thread_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX reply_thread_idx ON public.reply USING btree (thread_id, created_at);


--
-- Name: thread_assignee_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_assignee_idx ON public.thread USING btree (assignee_id) WHERE (assignee_id IS NOT NULL);


--
-- Name: thread_author_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_author_idx ON public.thread USING btree (author_id, created_at DESC);


--
-- Name: thread_closed_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_closed_idx ON public.thread USING btree (type, closed_at) WHERE (closed_at IS NOT NULL);


--
-- Name: thread_due_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_due_idx ON public.thread USING btree (due_at) WHERE ((closed_at IS NULL) AND (due_at IS NOT NULL));


--
-- Name: thread_event_thread_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_event_thread_idx ON public.thread_event USING btree (thread_id, at);


--
-- Name: thread_org_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_org_idx ON public.thread USING btree (org_id, type, last_activity_at DESC) WHERE (org_id IS NOT NULL);


--
-- Name: thread_participants_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_participants_idx ON public.thread USING gin (participants);


--
-- Name: thread_run_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_run_idx ON public.thread USING btree (run_id, type, last_activity_at DESC) WHERE (run_id IS NOT NULL);


--
-- Name: thread_search_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_search_idx ON public.thread USING gin (search);


--
-- Name: thread_target_reply_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_target_reply_idx ON public.thread USING btree (target_reply_id) WHERE (target_reply_id IS NOT NULL);


--
-- Name: thread_target_thread_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_target_thread_idx ON public.thread USING btree (target_thread_id) WHERE (target_thread_id IS NOT NULL);


--
-- Name: thread_type_activity_idx; Type: INDEX; Schema: public; Owner: -
--

CREATE INDEX thread_type_activity_idx ON public.thread USING btree (type, status, last_activity_at DESC);


--
-- Name: forum_user forum_user_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER forum_user_updated_at BEFORE UPDATE ON public.forum_user FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: reply reply_after_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reply_after_insert AFTER INSERT ON public.reply FOR EACH ROW EXECUTE FUNCTION public.reply_after_insert();


--
-- Name: reply reply_before_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reply_before_update BEFORE UPDATE ON public.reply FOR EACH ROW EXECUTE FUNCTION public.reply_before_update();


--
-- Name: reply reply_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER reply_updated_at BEFORE UPDATE ON public.reply FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: thread thread_after_write; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER thread_after_write AFTER INSERT OR UPDATE ON public.thread FOR EACH ROW EXECUTE FUNCTION public.thread_after_write();


--
-- Name: thread thread_before_insert; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER thread_before_insert BEFORE INSERT ON public.thread FOR EACH ROW EXECUTE FUNCTION public.thread_before_insert();


--
-- Name: thread thread_before_update; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER thread_before_update BEFORE UPDATE ON public.thread FOR EACH ROW EXECUTE FUNCTION public.thread_before_update();


--
-- Name: thread_event thread_event_no_change; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER thread_event_no_change BEFORE DELETE OR UPDATE ON public.thread_event FOR EACH ROW WHEN ((current_setting('forum.cleanup'::text, true) IS DISTINCT FROM 'on'::text)) EXECUTE FUNCTION public.forbid_change();


--
-- Name: thread thread_updated_at; Type: TRIGGER; Schema: public; Owner: -
--

CREATE TRIGGER thread_updated_at BEFORE UPDATE ON public.thread FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();


--
-- Name: attachment attachment_reply_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attachment
    ADD CONSTRAINT attachment_reply_id_fkey FOREIGN KEY (reply_id) REFERENCES public.reply(id) ON DELETE CASCADE;


--
-- Name: attachment attachment_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.attachment
    ADD CONSTRAINT attachment_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES public.thread(id) ON DELETE CASCADE;


--
-- Name: reply reply_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.reply
    ADD CONSTRAINT reply_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES public.thread(id) ON DELETE CASCADE;


--
-- Name: thread_event thread_event_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread_event
    ADD CONSTRAINT thread_event_thread_id_fkey FOREIGN KEY (thread_id) REFERENCES public.thread(id) ON DELETE CASCADE;


--
-- Name: thread thread_target_reply_fk; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread
    ADD CONSTRAINT thread_target_reply_fk FOREIGN KEY (target_reply_id) REFERENCES public.reply(id);


--
-- Name: thread thread_target_thread_id_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread
    ADD CONSTRAINT thread_target_thread_id_fkey FOREIGN KEY (target_thread_id) REFERENCES public.thread(id);


--
-- Name: thread thread_type_fkey; Type: FK CONSTRAINT; Schema: public; Owner: -
--

ALTER TABLE ONLY public.thread
    ADD CONSTRAINT thread_type_fkey FOREIGN KEY (type) REFERENCES public.thread_type(type);


--
-- Name: attachment; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.attachment ENABLE ROW LEVEL SECURITY;

--
-- Name: attachment attachment_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY attachment_insert ON public.attachment FOR INSERT TO forum_app WITH CHECK (((uploaded_by = public.forum_uid()) AND (scan_status = 'pending'::text) AND
CASE
    WHEN (reply_id IS NULL) THEN (EXISTS ( SELECT 1
       FROM public.thread t
      WHERE ((t.id = attachment.thread_id) AND (t.author_id = public.forum_uid()))))
    ELSE (EXISTS ( SELECT 1
       FROM public.reply r
      WHERE ((r.id = attachment.reply_id) AND (r.author_id = public.forum_uid()) AND (r.thread_id = attachment.thread_id))))
END));


--
-- Name: attachment attachment_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY attachment_select ON public.attachment FOR SELECT TO forum_app USING (
CASE
    WHEN (reply_id IS NULL) THEN (EXISTS ( SELECT 1
       FROM public.thread t
      WHERE (t.id = attachment.thread_id)))
    ELSE (EXISTS ( SELECT 1
       FROM public.reply r
      WHERE (r.id = attachment.reply_id)))
END);


--
-- Name: attachment attachment_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY attachment_worker ON public.attachment TO forum_worker USING (true) WITH CHECK (true);


--
-- Name: forum_user; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.forum_user ENABLE ROW LEVEL SECURITY;

--
-- Name: forum_user forum_user_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY forum_user_insert ON public.forum_user FOR INSERT TO forum_app WITH CHECK ((user_id = public.forum_uid()));


--
-- Name: forum_user forum_user_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY forum_user_select ON public.forum_user FOR SELECT TO forum_app USING ((public.forum_uid() IS NOT NULL));


--
-- Name: forum_user forum_user_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY forum_user_update ON public.forum_user FOR UPDATE TO forum_app USING (((user_id = public.forum_uid()) AND (erased_at IS NULL))) WITH CHECK (((user_id = public.forum_uid()) AND (erased_at IS NULL)));


--
-- Name: forum_user forum_user_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY forum_user_worker ON public.forum_user TO forum_worker USING (true) WITH CHECK (true);


--
-- Name: outbox; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.outbox ENABLE ROW LEVEL SECURITY;

--
-- Name: outbox outbox_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY outbox_worker ON public.outbox TO forum_worker USING (true) WITH CHECK (true);


--
-- Name: reply; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.reply ENABLE ROW LEVEL SECURITY;

--
-- Name: reply reply_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY reply_insert ON public.reply FOR INSERT TO forum_app WITH CHECK (((author_id = public.forum_uid()) AND (EXISTS ( SELECT 1
   FROM public.thread t
  WHERE ((t.id = reply.thread_id) AND public.forum_can_reply(t.type, t.audience, t.status, t.run_id, t.course_id, t.org_id) AND ((NOT reply.internal) OR public.forum_is_handler(t.type, t.audience, t.run_id, t.course_id, t.org_id)))))));


--
-- Name: reply reply_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY reply_select ON public.reply FOR SELECT TO forum_app USING ((EXISTS ( SELECT 1
   FROM public.thread t
  WHERE ((t.id = reply.thread_id) AND (public.forum_is_handler(t.type, t.audience, t.run_id, t.course_id, t.org_id) OR ((NOT reply.internal) AND ((reply.status = 'visible'::text) OR (reply.author_id = public.forum_uid()))))))));


--
-- Name: reply reply_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY reply_update ON public.reply FOR UPDATE TO forum_app USING ((EXISTS ( SELECT 1
   FROM public.thread t
  WHERE ((t.id = reply.thread_id) AND (public.forum_is_handler(t.type, t.audience, t.run_id, t.course_id, t.org_id) OR ((reply.author_id = public.forum_uid()) AND (NOT reply.internal))))))) WITH CHECK ((EXISTS ( SELECT 1
   FROM public.thread t
  WHERE (t.id = reply.thread_id))));


--
-- Name: reply reply_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY reply_worker ON public.reply TO forum_worker USING (true) WITH CHECK (true);


--
-- Name: thread; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.thread ENABLE ROW LEVEL SECURITY;

--
-- Name: thread_event; Type: ROW SECURITY; Schema: public; Owner: -
--

ALTER TABLE public.thread_event ENABLE ROW LEVEL SECURITY;

--
-- Name: thread_event thread_event_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_event_select ON public.thread_event FOR SELECT TO forum_app USING ((EXISTS ( SELECT 1
   FROM public.thread t
  WHERE ((t.id = thread_event.thread_id) AND public.forum_is_handler(t.type, t.audience, t.run_id, t.course_id, t.org_id)))));


--
-- Name: thread_event thread_event_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_event_worker ON public.thread_event TO forum_worker USING (true) WITH CHECK (true);


--
-- Name: thread thread_insert; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_insert ON public.thread FOR INSERT TO forum_app WITH CHECK (((author_id = public.forum_uid()) AND public.forum_can_create(type, audience, run_id, course_id, org_id)));


--
-- Name: thread thread_select; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_select ON public.thread FOR SELECT TO forum_app USING (public.forum_thread_visible(type, audience, status, author_id, participants, run_id, course_id, org_id));


--
-- Name: thread thread_update; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_update ON public.thread FOR UPDATE TO forum_app USING ((public.forum_thread_visible(type, audience, status, author_id, participants, run_id, course_id, org_id) AND ((author_id = public.forum_uid()) OR public.forum_is_handler(type, audience, run_id, course_id, org_id)))) WITH CHECK (public.forum_thread_visible(type, audience, status, author_id, participants, run_id, course_id, org_id));


--
-- Name: thread thread_worker; Type: POLICY; Schema: public; Owner: -
--

CREATE POLICY thread_worker ON public.thread TO forum_worker USING (true) WITH CHECK (true);


--
-- PostgreSQL database dump complete
--

\unrestrict dbmate


--
-- Dbmate schema migrations
--

INSERT INTO public.schema_migrations (version) VALUES
    ('20261216000000'),
    ('20261216000100'),
    ('20261216000200'),
    ('20261216000300'),
    ('20261216000400'),
    ('20261216000500');
