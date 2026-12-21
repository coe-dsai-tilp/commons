<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { can, db, isStaff, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';
  import type { Run } from '#lib/api/schema.ts';

  let status = $state('');
  let name = $state('');
  let forkOf = $state('');
  // GET /runs?status= : the Runs the caller works on, newest first.
  const list = $derived(db.runs.filter((r) => !status || r.status === status));
  const toApprove = $derived(can('run.approve') ? db.runs.filter((r) => r.status === 'submitted') : []);
  const sentBack = $derived(can('run.write') ? db.runs.filter((r) => r.status === 'draft' && db.rejections[r.id]) : []);
  const failed = $derived(db.jobs.filter((j) => j.status === 'failed'));

  // POST /courses/{course}/runs
  function create() {
    if (!name.trim()) return say('422 validation: a name is required.');
    const n = db.runs.length + 1;
    const code = (0x0c0 + n).toString(16).padStart(3, '0');
    db.runs.push({ ...(JSON.parse(JSON.stringify(db.runs[0])) as Run), id: `run-t${n}`, code, short: `a3f-${code}`, name, status: 'draft', access_mode: 'closed', access_audience: null, current_rev: null, starts_at: null, ends_at: null, enrol_opens_at: null, enrol_closes_at: null, created_at: now, updated_at: now });
    say(`201 draft run created. Job repo.create queued${forkOf ? `, copying ${forkOf}` : ''}.`);
    name = '';
  }
</script>

<Page title="Staff: runs" scenarios="04a, 12, 14">
  {#if isStaff()}
    {#if toApprove.length || sentBack.length || failed.length}
      <Box title="Needs your attention">
        <ul class="list-disc pl-5">
          {#each toApprove as r (r.id)}<li>Waiting for approval: <a class="underline" href="/staff/runs/{r.id}">{r.name}</a></li>{/each}
          {#each sentBack as r (r.id)}<li>Sent back to draft: <a class="underline" href="/staff/runs/{r.id}">{r.name}</a>. Reason: {db.rejections[r.id].reason}</li>{/each}
          {#each failed as j (j.id)}<li>Failed job {j.kind} on <a class="underline" href="/staff/runs/{j.run}/revisions">{db.runs.find((r) => r.id === j.run)?.name}</a>, rolled back</li>{/each}
        </ul>
      </Box>
    {/if}
    <Box title="All runs you work on">
      <Select label="Filter by status" options={['', 'draft', 'submitted', 'scheduled', 'enrolling', 'running', 'closed', 'archived', 'suspended']} bind:value={status} />
      <Table caption="Runs you can manage" head={['Run', 'Course', 'Id', 'Status', 'Access', 'Rev']}>
        {#each list as r (r.id)}
          <tr>
            <td><a class="underline" href="/staff/runs/{r.id}">{r.name}</a></td>
            <td>{r.course.title}</td><td>{r.short}</td><td>{r.status}</td><td>{r.access_mode}</td><td>{r.current_rev ?? '-'}</td>
          </tr>
        {:else}
          <tr><td colspan="6">No run has that status.</td></tr>
        {/each}
      </Table>
    </Box>
    {#if can('run.create')}
      <Box title="New run of Data literacy">
        <Input label="Name" bind:value={name} />
        <Select label="Copy repository from (optional)" options={['', ...db.runs.map((r) => r.short)]} bind:value={forkOf} />
        <Button onclick={create}>Create draft</Button>
        <p class="text-sm">You become its author and course moderator.</p>
      </Box>
    {/if}
  {:else}
    <Guard need="run.write">{null}</Guard>
  {/if}
</Page>
