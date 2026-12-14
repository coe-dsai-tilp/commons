<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Button from '#lib/components/Button.svelte';
  import Table from '#lib/components/Table.svelte';
  import { db, say, ui } from '#lib/stub/db.svelte.ts';
  import type { Enrolment } from '#lib/api/schema.ts';

  const mine = $derived(db.enrolments.filter((e) => e.user.id === ui.persona));

  // POST /enrolments/{id}/withdraw
  function withdraw(e: Enrolment) {
    e.status = 'withdrawn';
    say('Withdrawn. The learner grant has ended. Progress is kept.');
  }
</script>

<Page title="My learning" scenarios="05, 13">
  <Table caption="My enrolments" head={['Course', 'Run', 'Status', 'Enrolled', 'Action']}>
    {#each mine as e (e.id)}
      <tr>
        <td>{db.runs.find((r) => r.id === e.run.id)?.course.title}</td>
        <td><a class="underline" href="/me/enrolments/{e.id}">{e.run.name}</a></td>
        <td>{e.status}</td>
        <td>{e.enrolled_at}</td>
        <td>
          {#if e.status === 'enrolled'}<Button onclick={() => withdraw(e)}>Withdraw</Button>
          {:else}<a class="underline" href="/runs/{e.run.id}">Open run</a>{/if}
        </td>
      </tr>
    {:else}
      <tr><td colspan="5">No enrolments. <a class="underline" href="/">Browse</a></td></tr>
    {/each}
  </Table>
</Page>
