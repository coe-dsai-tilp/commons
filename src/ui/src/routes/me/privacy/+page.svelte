<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Check from '#lib/components/Check.svelte';
  import Table from '#lib/components/Table.svelte';
  import { audit, me, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';
  import { history } from './stub.ts';

  let ledger = $state([...history]);
  // Consent twice before sending; the request says confirm_irreversible (api.md 5.1, decided 2026-12-17).
  let first = $state(false);
  let second = $state(false);
  const grace = '7 days'; // platform setting erasure_grace_period, default P7D
  const marketing = $derived(ledger.filter((c) => c.purpose === 'marketing').at(-1)?.action);

  // POST /users/me/consents. The ledger is append-only.
  function append(action: 'grant' | 'withdraw') {
    ledger.push({ ...history[1], id: `c${ledger.length + 1}`, action, recorded_at: now });
    say(action === 'withdraw' ? 'Withdrawn. That processing stops.' : 'Consent recorded.');
  }

  // POST /users/me/erasure {"confirm_irreversible": true}. There is no cancel call.
  function erase() {
    if (!first || !second) return say('422 validation: confirm both boxes.');
    const u = me();
    if (u) u.status = 'erasure_pending';
    audit('user.erasure_request', 'user', { confirm_irreversible: true });
    say('202 erasure queued. This cannot be undone from your account.');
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
      <p>Erasure is pending. Your account is suspended and will be erased after the grace period ({grace}).</p>
      <p class="text-sm">You cannot stop it yourself. Only a platform administrator can, within the grace period. To ask, write to the privacy officer.</p>
    {:else}
      <ul class="list-disc pl-5 text-sm">
        <li>Erased: profile, preferences, progress, forum authorship. Your display name becomes "erased user".</li>
        <li>Kept: certificate serial and signature, and audit records for the legal period.</li>
        <li>An institution you linked to keeps its own copy.</li>
        <li>It happens after a grace period of {grace}. You cannot cancel it from your account.</li>
      </ul>
      <p class="text-sm">You will be asked to sign in again before the request is sent.</p>
      <Check label="I want my account and personal data erased" bind:checked={first} />
      {#if first}<Check label="I understand this is irreversible and I cannot cancel it" bind:checked={second} />{/if}
      <Button disabled={!first || !second} onclick={erase}>Delete my account</Button>
    {/if}
  </Box>
</Page>
