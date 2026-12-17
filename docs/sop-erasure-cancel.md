# SOP: stopping an erasure

**Draft, 2026-12-17.** Erasure is irreversible for the User (api.md section
5.1). This is the only way to stop one, and only within the grace period.
Nothing here has been run: the workers are not built yet. All steps are
_(assumed)_.

## Before you start

- A `platform_admin` with server access does it.
- Get the request in writing, and check that it comes from the person.
- If the erasure has run, stop: it cannot be reversed.

## Steps

In one database transaction:

1. Lock the User. Go on only if `status` is `erasure_pending`.
2. End the Job, so the sweeper does not send it again:

   ```sql
   UPDATE job
      SET status = 'succeeded', result = '{"erased": false}',
          finished_at = now()
    WHERE kind = 'user.erasure' AND created_by = :'user_id'
      AND status = 'queued';
   ```

   If no row changes, roll back: the worker has the Job.
3. Restore `status` from `meta.erasure_from`, and remove that key. A
   suspension stays.
4. Insert an AuditEvent `user.erasure_cancel`, with the operator as actor and
   the reason and ticket in `detail`.

After the commit, check that the User can sign in, and tell them.

## Grace period

It is the platform setting `erasure_grace_period`, default `P7D`.
