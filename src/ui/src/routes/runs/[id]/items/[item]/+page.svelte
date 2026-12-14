<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import { db, findRun, isEnrolled, openThread, readable, say } from '#lib/stub/db.svelte.ts';
  import { items } from '#lib/stub/data.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  const all = $derived(items(run.code).filter((i) => !i.flags.hidden));
  const at = $derived(all.findIndex((i) => i.item_id === page.params.item));
  const item = $derived(all[at] ?? error(404, 'No such item'));
  const access = $derived(readable(run, item));

  // PUT /enrolments/{id}/progress/{item_id}
  function mark(state: string) {
    db.progress[item.item_id] = state;
    say(`Progress saved: ${state}.`);
  }
</script>

<Page title={item.title} scenarios="05, 10, 11">
  <p><a class="underline" href="/runs/{run.id}">{run.name}</a> / {item.module}</p>
  {#if !access.ok}
    <Box title="Not available"><p>{access.why}. <a class="underline" href="/runs/{run.id}/enrol">Enrol</a></p></Box>
  {:else}
    <p class="text-sm">Served as: {access.why}</p>
    {#if item.kind === 'video'}
      <Box title="Video">
        <div class="flex aspect-video items-center justify-center bg-gray-300" role="img" aria-label="Video placeholder: {item.title}">video</div>
        <div class="flex gap-2">
          <Button aria-label="Play or pause video">Play / pause</Button>
          <Button aria-label="Toggle captions">Captions</Button>
        </div>
      </Box>
      <Box title="Transcript"><p>Welcome to the course. In week one we read charts.</p></Box>
    {:else if item.kind === 'quiz'}
      <Box title="Quiz (future)">
        <fieldset disabled class="space-y-1">
          <legend>1. Which chart shows change over time?</legend>
          <label class="block"><input type="radio" name="q1" /> Line chart</label>
          <label class="block"><input type="radio" name="q1" /> Pie chart</label>
        </fieldset>
        <p class="text-sm">Quizzes are out of scope. Only the question bank exists.</p>
      </Box>
    {:else}
      <Box title="Reading">
        <p>A chart has axes, units and a source. Check all three.</p>
        <div class="flex h-40 items-center justify-center bg-gray-300" role="img" aria-label="Bar chart: sales rise from 2 to 5 over four quarters">image</div>
        <math display="block" aria-label="mean equals sum over n"><mover><mi>x</mi><mo>¯</mo></mover><mo>=</mo><mfrac><mrow><mo>∑</mo><mi>x</mi></mrow><mi>n</mi></mfrac></math>
      </Box>
    {/if}
    {#if isEnrolled(run.id)}
      <div class="flex gap-2">
        <Button onclick={() => mark('in_progress')}>Mark in progress</Button>
        <Button onclick={() => mark('done')}>Mark done</Button>
        <span>State: {db.progress[item.item_id] ?? 'not_started'}</span>
      </div>
    {/if}
    <Button onclick={() => openThread('content_report', `Accessibility: ${item.title}`)}>Report an accessibility problem</Button>
  {/if}
  <nav aria-label="Items" class="flex justify-between">
    {#if all[at - 1]}<a class="underline" href="/runs/{run.id}/items/{all[at - 1].item_id}">Previous</a>{:else}<span></span>{/if}
    {#if all[at + 1]}<a class="underline" href="/runs/{run.id}/items/{all[at + 1].item_id}">Next</a>{/if}
  </nav>
</Page>
