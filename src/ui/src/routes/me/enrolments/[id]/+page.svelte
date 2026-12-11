<script lang="ts">
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import { courseOf, db, findRun, me, say, ui } from '#lib/stub/db.svelte.ts';
  import { items, now } from '#lib/stub/data.ts';

  // GET /enrolments/{id} is for the owner only.
  const e = $derived(db.enrolments.find((x) => x.id === page.params.id && x.user.id === ui.persona));
  const run = $derived(e && findRun(e.run.id));
  const list = $derived(run ? items(run.code).filter((i) => !i.flags.hidden) : []);
  const done = $derived(list.filter((i) => db.progress[i.item_id] === 'done').length);
  const complete = $derived(done === list.length);
</script>

{#if !e || !run}
  <p>404. No such enrolment for this persona.</p>
{:else}
<Page title="Progress: {run.name}" scenarios="05, 06">
  <p>{done} of {list.length} items done. Status: {complete ? 'completed' : e.status}.</p>
  <progress max={list.length} value={done} aria-label="Items done"></progress>
  <ul class="list-disc pl-5">
    {#each list as i (i.item_id)}
      <li><a class="underline" href="/runs/{run.id}/items/{i.item_id}">{i.title}</a>: {db.progress[i.item_id] ?? 'not_started'}</li>
    {/each}
  </ul>
  <Button onclick={() => list.forEach((i) => (db.progress[i.item_id] = 'done'))}>Prototype: finish all items</Button>
  <Box title="Certificate">
    {#if complete}
      <p>{me()?.legal_name}, {courseOf(run).title}, {run.name}, issued {now}.</p>
      <p>Serial CMN-2026-000042</p>
      <Button onclick={() => say('A signed, short-lived download link would open here.')}>Download PDF</Button>
      <p class="text-sm"><a class="underline" href="/verify">Public verification (future)</a></p>
    {:else}
      <p>Not issued yet. Finish every item.</p>
    {/if}
  </Box>
</Page>
{/if}
