# SOP: failed Jobs

**Draft, 2026-12-17.** For the rare Job that its starter cannot try again
(api.md section 3, Failed Jobs). Done by an operator with server access.
Nothing here has been run: the workers are not built yet. All steps are
_(assumed)_.

## Which Jobs need this

`run.purge`, `run.rebuild_public` after access was narrowed, `repo.create`,
`user.erasure` and system Jobs. For the first two and `user.erasure`, act at
once: content or personal data may still be exposed.

## Steps

1. Find the Job. The `incident` Notice and the `job.fail` AuditEvent name it.

   ```sql
   SELECT id, kind, status, run_id, attempts, problem
     FROM job WHERE status = 'failed' ORDER BY created_at;
   ```

2. Read `problem`, the failure trace and the worker log. Fix the cause first.
3. Queue it again. The sweeper re-sends a `queued` job created over 5 minutes
   ago, and workers are idempotent per job id (api.md, Queue and storage).

   ```sql
   UPDATE job
      SET status = 'queued', problem = NULL,
          started_at = NULL, finished_at = NULL
    WHERE id = :'job_id' AND status = 'failed';
   ```

4. Check that it reaches `succeeded`, and that the effect happened (the public
   copy is gone, the repository exists, the account is erased).
5. Record who did it, when and why, in the operations log.

Job rows go after 30 days. After that, work from the AuditEvent.
