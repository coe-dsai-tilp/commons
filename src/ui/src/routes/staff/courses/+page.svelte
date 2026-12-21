<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import Table from '#lib/components/Table.svelte';
  import { can, current, db, say } from '#lib/stub/db.svelte.ts';
  import { now, org } from '#lib/stub/data.ts';

  let slug = $state('');
  let title = $state('');
  let summary = $state('');

  // POST /orgs/{id}/courses
  function create() {
    if (!/^[a-z][a-z0-9-]{2,39}$/.test(slug)) return say('422 validation: slug is 3 to 40 of a-z, 0-9 and hyphen, starting with a letter.');
    if (db.courses.some((c) => c.slug === slug)) return say('409 slug is taken.');
    if (!title.trim()) return say('422 validation: a title is required.');
    const n = db.courses.length + 1;
    db.courses.push({ id: `course-${n}`, code: (0xb10 + n).toString(16), slug, org, title, summary, meta: {}, current_runs: [], created_at: now, updated_at: now });
    say('201 course created.');
    slug = title = summary = '';
  }
</script>

<Page title="Courses" scenarios="04, 14">
  <Guard need="course.update">
    <!-- GET /orgs/{id}/courses: holders of course.update also see Courses with no current Run (api.md 5.3). -->
    <Table caption="Courses of {org.name}" head={['Course', 'Code', 'Current runs', 'Note']}>
      {#each db.courses as c (c.id)}
        {@const n = db.runs.filter((r) => r.course.id === c.id && current(r)).length}
        <tr>
          <td><a class="underline" href="/courses/{c.slug}">{c.title}</a></td><td>{c.code}</td><td>{n}</td>
          <td>{n ? '' : 'No current run. Hidden from the public catalogue.'}</td>
        </tr>
      {/each}
    </Table>
    {#if can('course.create')}
      <Box title="New course in {org.name}">
        <Input label="Slug" bind:value={slug} />
        <Input label="Title" bind:value={title} />
        <Input label="Summary" bind:value={summary} />
        <Button onclick={create}>Create course</Button>
      </Box>
    {/if}
  </Guard>
</Page>
