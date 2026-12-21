<script lang="ts">
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Check from '#lib/components/Check.svelte';
  import { db, findRun, say, ui } from '#lib/stub/db.svelte.ts';
  import { items } from '#lib/stub/data.ts';

  // GET /enrolments/{id} is for the owner only.
  const e = $derived(db.enrolments.find((x) => x.id === page.params.id && x.user.id === ui.persona));
  const run = $derived(e && findRun(e.run.id));
  const list = $derived(run ? items(run.code).filter((i) => !i.flags.hidden) : []);
  const done = $derived(list.filter((i) => db.progress[i.item_id] === 'done').length);
  let markAll = $state(false);

  // POST /enrolments/{id}/complete {mark_items_done} (api.md 5.7). Only from enrolled.
  function complete() {
    if (!e) return;
    if (e.status !== 'enrolled') return say('409 invalid-transition.');
    if (markAll) list.forEach((i) => (db.progress[i.item_id] = 'done'));
    e.status = 'completed';
    e.progress_summary = { ...e.progress_summary, done: markAll ? list.length : done };
    say('200 marked complete. It stays completed even if items are added later.');
  }
</script>

{#if !e || !run}
  <p>404. No such enrolment for this persona.</p>
{:else}
<Page title="Progress: {run.name}" scenarios="05, 06">
  <p>Status <strong>{e.status}</strong>. {done} of {list.length} items done. <a class="underline" href="/runs/{run.id}">Open the run</a></p>
  <progress max={list.length} value={done} aria-label="Items done"></progress>
  <Box title="Items">
    <ul class="list-disc pl-5">
      {#each list as i (i.item_id)}
        <li><a class="underline" href="/runs/{run.id}/items/{i.item_id}">{i.title}</a>: {db.progress[i.item_id] ?? 'not_started'}</li>
      {/each}
    </ul>
    <p class="text-sm">The run is completed for you when every item is done.</p>
  </Box>
  {#if e.status === 'enrolled'}
    <Box title="Mark this run complete">
      <p class="text-sm">You can mark it complete even with items unfinished.</p>
      {#if done < list.length}<Check label="Also mark the {list.length - done} unfinished items done" bind:checked={markAll} />{/if}
      <Button onclick={complete}>Mark complete</Button>
    </Box>
  {/if}
  <Box title="Certificate">
    {#if e.status === 'certified'}
      <p>Issued. <Button onclick={() => say('A signed, short-lived download link would open here.')}>Download PDF</Button></p>
    {:else}
      <p>Not issued. Certificates need quizzes and certificate rules, which are future work.</p>
    {/if}
  </Box>
</Page>
{/if}
