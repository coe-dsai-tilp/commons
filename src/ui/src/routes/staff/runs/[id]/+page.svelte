<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { act, actions, allowed, can, findRun, isStaff, say } from '#lib/stub/db.svelte.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  let reason = $state('');
  let form = $state({ starts_at: '', ends_at: '', enrol_opens_at: '', enrol_closes_at: '', capacity: '', pass_mark: '', access_mode: 'closed', access_audience: 'all' });
  const dates = ['starts_at', 'ends_at', 'enrol_opens_at', 'enrol_closes_at'] as const;

  // Reload the form when another run is opened.
  $effect(() => {
    const r = findRun(page.params.id ?? '');
    if (!r) return;
    for (const k of dates) form[k] = r[k] ?? '';
    form.capacity = String(r.capacity ?? '');
    form.pass_mark = String(r.certificate_rules?.pass_mark ?? '');
    form.access_mode = r.access_mode;
    form.access_audience = r.access_audience ?? 'all';
  });

  // PATCH /runs/{run} with If-Match
  function save() {
    for (const k of dates) run[k] = form[k] || null;
    run.capacity = form.capacity ? Number(form.capacity) : null;
    run.certificate_rules = form.pass_mark ? { pass_mark: Number(form.pass_mark) } : null;
    run.access_mode = form.access_mode as typeof run.access_mode;
    run.access_audience = run.access_mode === 'closed' ? null : (form.access_audience as 'all' | 'run_auditor');
    say('200 saved. If access narrowed, the public copy is purged.');
  }
</script>

<Page title="Manage: {run.name}" scenarios="04a, 12, 14">
  {#if !isStaff()}
    <Guard need="run.write">{null}</Guard>
  {:else}
    <p>Status <strong>{run.status}</strong>. Revision {run.current_rev ?? 'none'}. <a class="underline" href="/runs/{run.id}">Learner view</a></p>
    <p class="text-sm break-all">Repository (SSH only): {run.repo_ssh_url}</p>
    {#if can('run.write')}
      <p><a class="underline" href="/staff/runs/{run.id}/revisions">Content, revisions and schedule</a></p>
      <Box title="Settings">
        {#each dates as k (k)}<Input label="{k} (IST, +05:30)" bind:value={form[k]} />{/each}
        <Input label="Capacity" type="text" inputmode="numeric" bind:value={form.capacity} />
        <Input label="Certificate pass mark" type="text" inputmode="numeric" bind:value={form.pass_mark} />
        <Select label="Access mode" options={['open', 'preview', 'closed']} bind:value={form.access_mode} />
        {#if form.access_mode !== 'closed'}<Select label="Audience" options={['all', 'run_auditor']} bind:value={form.access_audience} />{/if}
        <Button onclick={save}>Save</Button>
      </Box>
    {/if}
    <Box title="State">
      <Input label="Reason (needed to reject, take down or restore)" bind:value={reason} />
      <div class="flex flex-wrap gap-2">
        {#each actions as a (a)}
          <Button disabled={!allowed(run, a)} onclick={() => { act(run, a, reason); reason = ''; }}>{a === 'suspend' ? 'take down' : a}</Button>
        {/each}
      </div>
      <p class="text-sm">Taking down hides the run, blocks content, purges the public copy and tells learners. Certificates stay valid.</p>
    </Box>
  {/if}
</Page>
