-- Question bank versions, uploads and jobs.

-- migrate:up
SET LOCAL lock_timeout = '5s';

-- One row per version. A version is immutable.
CREATE TABLE question_bank (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  course_id    uuid NOT NULL REFERENCES course (id),
  name         text NOT NULL
               CHECK (name ~ '^[a-z0-9]+(-[a-z0-9]+)*$' AND length(name) BETWEEN 3 AND 64),
  version_no   integer NOT NULL CHECK (version_no >= 1),
  note         text,
  sha256       text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
  s3_key       text NOT NULL,
  question_ids jsonb NOT NULL CHECK (jsonb_typeof(question_ids) = 'array'),
  created_by   uuid NOT NULL REFERENCES app_user (id),
  created_at   timestamptz NOT NULL DEFAULT now(),
  UNIQUE (course_id, name, version_no)
);
CREATE TRIGGER question_bank_append_only BEFORE UPDATE OR DELETE ON question_bank
  FOR EACH ROW EXECUTE FUNCTION forbid_change();
CREATE TRIGGER question_bank_no_truncate BEFORE TRUNCATE ON question_bank
  FOR EACH STATEMENT EXECUTE FUNCTION forbid_change();
REVOKE UPDATE, DELETE ON question_bank FROM commons_app;

CREATE TABLE upload (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by   uuid NOT NULL REFERENCES app_user (id),
  run_id       uuid REFERENCES run (id),
  course_id    uuid REFERENCES course (id),
  s3_key       text NOT NULL,
  s3_upload_id text NOT NULL,
  size_bytes   bigint NOT NULL CHECK (size_bytes > 0),
  sha256       text NOT NULL CHECK (sha256 ~ '^[0-9a-f]{64}$'),
  part_size    integer NOT NULL CHECK (part_size > 0),
  parts_total  integer NOT NULL CHECK (parts_total > 0),
  status       text NOT NULL DEFAULT 'open'
               CHECK (status IN ('open', 'complete', 'aborted', 'expired')),
  expires_at   timestamptz NOT NULL,
  created_at   timestamptz NOT NULL DEFAULT now(),
  updated_at   timestamptz NOT NULL DEFAULT now(),
  -- A Run upload or a question bank upload, never both.
  CONSTRAINT upload_one_target CHECK (num_nonnulls(run_id, course_id) = 1)
);
CREATE INDEX upload_run_id_idx ON upload (run_id);
CREATE INDEX upload_course_id_idx ON upload (course_id);
CREATE INDEX upload_created_by_idx ON upload (created_by);
CREATE INDEX upload_open_expiry_idx ON upload (expires_at) WHERE status = 'open';
CREATE TRIGGER upload_set_updated_at BEFORE UPDATE ON upload
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TABLE job (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  kind        text NOT NULL
              CHECK (kind IN ('revision.build', 'qb.build', 'run.purge', 'run.rebuild_public',
                              'repo.create', 'repo.sync_access', 'run.status_move',
                              'certificate.issue', 'user.erasure', 'system.identity_lock')),
  status      text NOT NULL DEFAULT 'queued'
              CHECK (status IN ('queued', 'processing', 'succeeded', 'failed')),
  created_by  uuid REFERENCES app_user (id),
  run_id      uuid REFERENCES run (id),
  course_id   uuid REFERENCES course (id),
  upload_id   uuid UNIQUE REFERENCES upload (id) ON DELETE SET NULL,
  -- The worker's input. The queue message carries only the job id.
  params      jsonb NOT NULL DEFAULT '{}' CHECK (jsonb_typeof(params) = 'object'),
  result      jsonb,
  problem     jsonb,
  warnings    jsonb NOT NULL DEFAULT '[]' CHECK (jsonb_typeof(warnings) = 'array'),
  attempts    integer NOT NULL DEFAULT 0 CHECK (attempts >= 0),
  started_at  timestamptz,
  finished_at timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now(),
  updated_at  timestamptz NOT NULL DEFAULT now(),
  CONSTRAINT job_finished_matches_status
    CHECK ((status IN ('succeeded', 'failed')) = (finished_at IS NOT NULL))
);
CREATE INDEX job_run_id_idx ON job (run_id);
CREATE INDEX job_course_id_idx ON job (course_id);
CREATE INDEX job_created_by_idx ON job (created_by);
-- For the sweeper that re-sends jobs left queued.
CREATE INDEX job_queued_idx ON job (created_at) WHERE status = 'queued';
CREATE INDEX job_created_at_idx ON job (created_at);
CREATE TRIGGER job_set_updated_at BEFORE UPDATE ON job
  FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- migrate:down
SET LOCAL lock_timeout = '5s';

DROP TABLE job;
DROP TABLE upload;
DROP TABLE question_bank;
