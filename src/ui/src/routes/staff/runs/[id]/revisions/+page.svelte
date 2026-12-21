<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Check from '#lib/components/Check.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { db, failJob, findRun, say } from '#lib/stub/db.svelte.ts';
  import { items, now } from '#lib/stub/data.ts';
  import { history, jobs } from './stub.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  const list = $derived(items(run.code));
  let revisions = $state(structuredClone(history));
  let queue = $state(structuredClone(jobs));
  let note = $state('');
  let commit = $state('');
  let drop = $state(false);
  let breaks = $state(false);
  let times: Record<string, { starts_at: string; ends_at: string }> = $state({});
  const slot = (id: string) => (times[id] ??= { starts_at: '', ends_at: '' });
  $effect.pre(() => list.forEach((i) => slot(i.item_id)));

  // POST /runs/{run}/revisions
  function append(kind: 'bundle' | 'forge' | 'schedule') {
    if (!note.trim()) return say('422 validation: a note is required.');
    if (kind === 'forge' && !/^[0-9a-f]{40}$/.test(commit)) return say('422 validation: give a full 40 character commit SHA on a protected branch.');
    if (drop) return say('409 item-ids-in-use: a used item is missing. Mark it hidden instead.');
    if (breaks && kind !== 'schedule') {
      failJob(run, 'revision.build', 'manifest.json: item a3f-0b4-03 has no title');
      note = '';
      return say('The build failed and was rolled back. No new revision. See Jobs and your notices.');
    }
    if (kind === 'schedule') {
      const bad = Object.entries(times).find(([, t]) => t.starts_at && t.ends_at && t.ends_at <= t.starts_at);
      if (bad) return say(`422 validation: ${bad[0]} ends before it starts.`);
    }
    run.current_rev = (run.current_rev ?? 0) + 1;
    revisions.unshift({ rev_no: run.current_rev, at: now, by: 'you', note });
    queue.unshift({ id: `job-${queue.length + 1}`, kind: 'revision.build', status: 'queued', warnings: '' });
    say(kind === 'schedule' ? `201 revision ${run.current_rev}.` : `202 build queued for revision ${run.current_rev}.`);
    note = '';
  }
</script>

<Page title="Content: {run.name}" scenarios="04a, 10, 14">
  <Guard need="revision.append">
    <p><a class="underline" href="/staff/runs/{run.id}">Back to the run</a></p>
    <Input label="Revision note (what changed and why)" bind:value={note} />
    <Box title="Upload a ZIP">
      <label class="block text-sm">Course bundle <input type="file" accept=".zip" /></label>
      <p class="text-sm">Sent in parts. Checked for unsafe paths, size, file types, malware and accessibility.</p>
      <Check label="Prototype: this bundle drops an item learners have used" bind:checked={drop} />
      <Check label="Prototype: this build fails" bind:checked={breaks} />
      <Button onclick={() => append('bundle')}>Upload and build</Button>
    </Box>
    <Box title="Build from the repository">
      <Input label="Commit SHA" bind:value={commit} />
      <Button onclick={() => append('forge')}>Build commit</Button>
    </Box>
    <Box title="Schedule (IST)">
      <Table caption="Item schedule" head={['Item', 'Flags', 'Starts', 'Ends']}>
        {#each list as i (i.item_id)}
          <tr>
            <td>{i.item_id} {i.title}</td>
            <td>{[i.flags.teaser && 'teaser', i.flags.preview && 'preview', i.flags.hidden && 'hidden'].filter(Boolean).join(', ')}</td>
            {#if times[i.item_id]}
              <td><input class="border" aria-label="Start of {i.title}" type="datetime-local" bind:value={times[i.item_id].starts_at} /></td>
              <td><input class="border" aria-label="End of {i.title}" type="datetime-local" bind:value={times[i.item_id].ends_at} /></td>
            {/if}
          </tr>
        {/each}
      </Table>
      <p class="text-sm">Teaser and preview flags come from the bundle manifest.</p>
      <Button onclick={() => append('schedule')}>Save schedule</Button>
    </Box>
    <Box title="Jobs">
      <Table caption="Build jobs" head={['Job', 'Kind', 'Status', 'Warnings or failure']}>
        {#each [...db.jobs.filter((j) => j.run === run.id), ...queue] as j (j.id)}
          <tr><td>{j.id}</td><td>{j.kind}</td><td>{j.status}</td><td>{'trace' in j && j.trace ? `Rolled back. ${j.trace}` : j.warnings}</td></tr>
        {/each}
      </Table>
      <p class="text-sm">A failed job is rolled back and you get a notice. There is no retry button: upload or build again.</p>
    </Box>
    <Box title="Revisions (append only)">
      <Table caption="Revisions" head={['Rev', 'When', 'By', 'Note']}>
        {#each revisions as r (r.rev_no)}<tr><td>{r.rev_no}</td><td>{r.at}</td><td>{r.by}</td><td>{r.note}</td></tr>{/each}
      </Table>
    </Box>
  </Guard>
</Page>
