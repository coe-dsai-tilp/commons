<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import { current, db, visibleRuns } from '#lib/stub/db.svelte.ts';
  import { items } from '#lib/stub/data.ts';

  const course = $derived(db.courses.find((c) => c.slug === page.params.slug) ?? error(404, 'No such course'));
  const mine = $derived(visibleRuns().filter((r) => r.course.id === course.id));
  const groups = $derived([
    ['Current runs', mine.filter(current)],
    ['Archive', mine.filter((r) => r.status === 'closed' || r.status === 'archived')]
  ] as const);
</script>

<Page title={course.title} scenarios="01, 11, 14">
  <p>{course.summary} Floated by {course.org.name}.</p>
  {#each groups as [title, list] (title)}
    <Box {title}>
      <ul class="list-disc pl-5">
        {#each list as r (r.id)}
          <li><a class="underline" href="/runs/{r.id}">{r.name}</a> ({r.status}, {r.access_mode})</li>
        {:else}
          <li>None.</li>
        {/each}
      </ul>
    </Box>
  {/each}
  {#if mine[0]}
    <Box title="Teasers">
      <ul class="list-disc pl-5">
        {#each items(mine[0].code).filter((i) => i.flags.teaser) as i (i.item_id)}<li>{i.title} ({i.kind})</li>{/each}
      </ul>
    </Box>
  {/if}
</Page>
