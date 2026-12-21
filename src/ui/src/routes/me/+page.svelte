<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Table from '#lib/components/Table.svelte';
  import { db, me, say, ui } from '#lib/stub/db.svelte.ts';
  import type { EnrolmentNext } from '#lib/api/pending.ts';

  const mine = $derived(db.enrolments.filter((e) => e.user.id === ui.persona));
  const unread = $derived((db.notices[ui.persona] ?? []).filter((n) => !n.read_at));
  const runOf = (e: EnrolmentNext) => db.runs.find((r) => r.id === e.run.id);

  // GET /users/me/enrolments, /users/me/completed-courses, /users/me/certificates, /users/me/withdrawals (api.md 5.7).
  // completed-courses does not repeat certified ones.
  const lists = $derived([
    ['Current', mine.filter((e) => e.status === 'enrolled')],
    ['Completed', mine.filter((e) => e.status === 'completed')],
    ['Certified', mine.filter((e) => e.status === 'certified')],
    ['Withdrawn', mine.filter((e) => e.status === 'withdrawn' || e.status === 'removed')]
  ] as const);

  // POST /enrolments/{id}/withdraw
  function withdraw(e: EnrolmentNext) {
    e.status = 'withdrawn';
    say('Withdrawn. The learner grant has ended. Progress is kept.');
  }
</script>

<Page title="My learning" scenarios="05, 13">
  <p>Welcome, {me()?.display_name}.</p>
  {#if unread.length}
    <Box title="Needs your attention">
      <ul class="list-disc pl-5">{#each unread as n (n.id)}<li>{n.kind}: {n.text}</li>{/each}</ul>
      <a class="underline" href="/me/notices">All notices</a>
    </Box>
  {/if}
  {#each lists as [title, list] (title)}
    <Box title="{title} ({list.length})">
      {#if list.length}
        <Table caption="{title} enrolments" head={['Course', 'Run', 'Progress', 'Action']}>
          {#each list as e (e.id)}
            <tr>
              <td>{runOf(e)?.course.title}</td>
              <td><a class="underline" href="/me/enrolments/{e.id}">{e.run.name}</a></td>
              <td>{e.progress_summary.done} of {e.progress_summary.total} done</td>
              <td>
                {#if e.status === 'enrolled'}
                  <div class="flex gap-2"><a class="underline" href="/runs/{e.run.id}">Continue</a><Button onclick={() => withdraw(e)}>Withdraw</Button></div>
                {:else}<a class="underline" href="/runs/{e.run.id}">Open run</a>{/if}
              </td>
            </tr>
          {/each}
        </Table>
      {:else if title === 'Current'}
        <p>No current runs. <a class="underline" href="/">Browse the catalogue</a></p>
      {:else}
        <p class="text-sm">None.</p>
      {/if}
    </Box>
  {/each}
</Page>
