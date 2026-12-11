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
  const list = $derived(db.runs.filter((r) => !status || r.status === status));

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
    <Select label="Status" options={['', 'draft', 'submitted', 'scheduled', 'enrolling', 'running', 'closed', 'archived', 'suspended']} bind:value={status} />
    <Table caption="Runs you can manage" head={['Run', 'Id', 'Status', 'Access', 'Rev']}>
      {#each list as r (r.id)}
        <tr>
          <td><a class="underline" href="/staff/runs/{r.id}">{r.name}</a></td>
          <td>{r.short}</td><td>{r.status}</td><td>{r.access_mode}</td><td>{r.current_rev ?? '-'}</td>
        </tr>
      {/each}
    </Table>
    {#if can('run.create')}
      <Box title="New run of Data literacy">
        <Input label="Name" bind:value={name} />
        <Select label="Copy repository from (optional)" options={['', ...db.runs.map((r) => r.short)]} bind:value={forkOf} />
        <Button onclick={create}>Create draft</Button>
      </Box>
    {/if}
  {:else}
    <Guard need="run.write">{null}</Guard>
  {/if}
</Page>
