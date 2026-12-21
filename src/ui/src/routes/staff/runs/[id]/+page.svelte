<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { act, actions, allowed, can, db, findRun, isStaff, saveDates, say } from '#lib/stub/db.svelte.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  const label: Record<string, string> = { submit: 'Submit for approval', approve: 'Approve', reject: 'Send back to draft', archive: 'Archive', suspend: 'Take down', restore: 'Restore' };
  const open = $derived(actions.filter((a) => allowed(run, a)));
  const history = $derived(db.dateHistory[run.id] ?? []);
  const rejected = $derived(db.rejections[run.id]);
  let reason = $state('');
  let form = $state({ name: '', starts_at: '', ends_at: '', enrol_opens_at: '', enrol_closes_at: '', capacity: '', access_mode: 'closed', access_audience: 'all' });
  const dates = ['enrol_opens_at', 'enrol_closes_at', 'starts_at', 'ends_at'] as const;

  // Reload the form when another run is opened.
  $effect(() => {
    const r = findRun(page.params.id ?? '');
    if (!r) return;
    form.name = r.name;
    for (const k of dates) form[k] = r[k] ?? '';
    form.capacity = String(r.capacity ?? '');
    form.access_mode = r.access_mode;
    form.access_audience = r.access_audience ?? 'all';
  });

  // PATCH /runs/{run} with If-Match
  function save() {
    if (!form.name.trim()) return say('422 validation: a name is required.');
    const before = run.status;
    run.name = form.name.trim();
    saveDates(run, Object.fromEntries(dates.map((k) => [k, form[k] || null])));
    run.capacity = form.capacity ? Number(form.capacity) : null;
    run.access_mode = form.access_mode as typeof run.access_mode;
    run.access_audience = run.access_mode === 'closed' ? null : (form.access_audience as 'all' | 'run_auditor');
    say(`200 saved.${run.status !== before ? ` The new dates moved the status to ${run.status}.` : ''} If access narrowed, the public copy is purged.`);
  }
</script>

<Page title="Manage: {run.name}" scenarios="04a, 12, 14">
  {#if !isStaff()}
    <Guard need="run.write">{null}</Guard>
  {:else}
    <p><a class="underline" href="/staff/runs">All runs</a> / {run.course.title} / {run.short}</p>
    <Box title="Status: {run.status}">
      <p>Revision {run.current_rev ?? 'none'}. <a class="underline" href="/runs/{run.id}">Learner view</a>{#if can('run.write')}&nbsp;| <a class="underline" href="/staff/runs/{run.id}/revisions">Content, revisions and schedule</a>{/if}</p>
      {#if rejected && run.status === 'draft'}
        <p><strong>Sent back to draft</strong> by {rejected.by} on {rejected.at}. Reason: {rejected.reason}</p>
        <p class="text-sm">Each author got a notice with this reason and a staff note in the forum to reply to.</p>
      {/if}
      {#if open.length}
        {#if open.some((a) => ['reject', 'suspend', 'restore'].includes(a))}
          <Input label="Reason (needed to send back, take down or restore)" bind:value={reason} />
        {/if}
        <div class="flex flex-wrap gap-2">
          {#each open as a (a)}
            <Button onclick={() => { act(run, a, reason); reason = ''; }}>{label[a]}</Button>
          {/each}
        </div>
      {:else}
        <p class="text-sm">No state action is open to you in this status.</p>
      {/if}
      {#if can('run.takedown')}<p class="text-sm">Taking down hides the run, blocks content, purges the public copy and tells learners. Certificates stay valid.</p>{/if}
    </Box>
    {#if can('run.write')}
      <Box title="Settings">
        <Input label="Name" bind:value={form.name} />
        <fieldset class="space-y-2">
          <legend class="font-bold">Dates (IST, +05:30)</legend>
          {#each dates as k (k)}<Input label={k.replaceAll('_', ' ')} bind:value={form[k]} />{/each}
          <p class="text-sm">Leave "ends at" empty for a self-paced run. Changing a date moves the status to what the dates imply, also backward.</p>
        </fieldset>
        <Input label="Capacity" type="text" inputmode="numeric" bind:value={form.capacity} />
        <Select label="Access mode" options={['open', 'preview', 'closed']} bind:value={form.access_mode} />
        {#if form.access_mode !== 'closed'}<Select label="Audience" options={['all', 'run_auditor']} bind:value={form.access_audience} />{/if}
        <p class="text-sm">Certificate rules are future work.</p>
        <Button onclick={save}>Save</Button>
      </Box>
      <Box title="Date history">
        <Table caption="Date changes, newest first" head={['Field', 'Old', 'New', 'By', 'When']}>
          {#each history as h, i (i)}<tr><td>{h.field}</td><td>{h.old ?? '-'}</td><td>{h.new ?? '-'}</td><td>{h.by}</td><td>{h.at}</td></tr>
          {:else}<tr><td colspan="5">No date has changed.</td></tr>{/each}
        </Table>
      </Box>
      <Box title="Repository">
        <p class="text-sm break-all">SSH only: {run.repo_ssh_url}</p>
      </Box>
    {/if}
  {/if}
</Page>
