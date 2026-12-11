<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Check from '#lib/components/Check.svelte';
  import Table from '#lib/components/Table.svelte';
  import { me, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';
  import { history } from './stub.ts';

  let ledger = $state([...history]);
  let sure = $state(false);
  const marketing = $derived(ledger.filter((c) => c.purpose === 'marketing').at(-1)?.action);

  // POST /users/me/consents. The ledger is append-only.
  function append(action: 'grant' | 'withdraw') {
    ledger.push({ ...history[1], id: `c${ledger.length + 1}`, action, recorded_at: now });
    say(action === 'withdraw' ? 'Withdrawn. That processing stops.' : 'Consent recorded.');
  }

  // POST /users/me/erasure and /users/me/erasure/cancel
  function erase() {
    const u = me();
    if (u) u.status = 'erasure_pending';
    say('202 erasure queued. You can cancel during the grace period.');
  }
  function cancel() {
    const u = me();
    if (u) u.status = 'active';
    sure = false;
    say('Erasure cancelled.');
  }
</script>

<Page title="Privacy" scenarios="08">
  <Box title="Your consents">
    <Table caption="Consent history" head={['Purpose', 'Action', 'When', 'Notice']}>
      {#each ledger as c (c.id)}
        <tr><td>{c.purpose}</td><td>{c.action}</td><td>{c.recorded_at}</td><td class="break-all">{c.notice_version}</td></tr>
      {/each}
    </Table>
    {#if marketing === 'grant'}
      <Button onclick={() => append('withdraw')}>Withdraw marketing</Button>
    {:else}
      <Button onclick={() => append('grant')}>Allow marketing</Button>
    {/if}
    <p class="text-sm">Withdrawing platform use is the same as deleting your account.</p>
  </Box>
  <Box title="Delete my account">
    {#if me()?.status === 'erasure_pending'}
      <p>Erasure is pending. Your account is suspended.</p>
      <Button onclick={cancel}>Cancel erasure</Button>
    {:else}
      <ul class="list-disc pl-5 text-sm">
        <li>Erased: profile, preferences, progress, forum authorship.</li>
        <li>Kept: certificate serial and signature, and audit records for the legal period.</li>
        <li>An institution you linked to keeps its own copy.</li>
      </ul>
      <Check label="I have signed in again and want my account erased" bind:checked={sure} />
      <Button disabled={!sure} onclick={erase}>Delete my account</Button>
    {/if}
  </Box>
</Page>
