<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Check from '#lib/components/Check.svelte';
  import { me } from '#lib/stub/db.svelte.ts';
  import { steps } from './stub.ts';

  let done = $state(steps.map(() => false));
</script>

<Page title="Breach incident" scenarios="09">
  {#if me() && ['privacy_officer', 'platform_admin'].includes(me()?.id ?? '')}
    <p class="text-sm">Not modelled in the API yet. A checklist only. The incident record lives in a private ticket tracker, not in the forum service.</p>
    <Box title="Runbook">
      {#each steps as s, i (s)}<Check label={s} bind:checked={done[i]} />{/each}
    </Box>
    <p><a class="underline" href="/admin/audit">Audit events</a> | <a class="underline" href="/admin/users">Suspend a user</a> | <a class="underline" href="/staff/runs">Take a run down</a></p>
  {:else}
    <p>403 forbidden.</p>
  {/if}
</Page>
