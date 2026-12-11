<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Button from '#lib/components/Button.svelte';
  import Table from '#lib/components/Table.svelte';
  import { db, findRun, say, ui } from '#lib/stub/db.svelte.ts';
  import type { Enrolment } from '#lib/api/schema.ts';

  const mine = $derived(db.enrolments.filter((e) => e.user.id === ui.persona));

  // POST /enrolments/{id}/withdraw
  function withdraw(e: Enrolment) {
    e.status = 'withdrawn';
    say('Withdrawn. The learner grant has ended. Progress is kept.');
  }
</script>

<Page title="My learning" scenarios="05, 13">
  <Table caption="My enrolments" head={['Run', 'Status', 'Enrolled', 'Action']}>
    {#each mine as e (e.id)}
      <tr>
        <td><a class="underline" href="/me/enrolments/{e.id}">{findRun(e.run.id)?.name ?? e.run.short}</a></td>
        <td>{e.status}</td>
        <td>{e.enrolled_at}</td>
        <td>
          {#if e.status === 'enrolled'}<Button onclick={() => withdraw(e)}>Withdraw</Button>
          {:else}<a class="underline" href="/runs/{e.run.id}">Open run</a>{/if}
        </td>
      </tr>
    {:else}
      <tr><td colspan="4">No enrolments. <a class="underline" href="/">Browse</a></td></tr>
    {/each}
  </Table>
</Page>
