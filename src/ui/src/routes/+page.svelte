<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Input from '#lib/components/Input.svelte';
  import { current, db } from '#lib/stub/db.svelte.ts';

  let q = $state('');
  const found = $derived(db.courses.filter((c) => `${c.title} ${c.summary}`.toLowerCase().includes(q.toLowerCase())));
</script>

<Page title="Catalogue" scenarios="01, 11, 14">
  <Input label="Search courses" type="search" bind:value={q} />
  {#each found as c (c.id)}
    <Box title={c.title}>
      <p>{c.summary}</p>
      <p class="text-sm">{c.org.name}. Current runs: {db.runs.filter((r) => r.course.id === c.id && current(r)).length}</p>
      <a class="underline" href="/courses/{c.slug}">Open {c.title}</a>
    </Box>
  {:else}
    <p>No course matches.</p>
  {/each}
</Page>
