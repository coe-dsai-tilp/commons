<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import { notices } from './stub.ts';

  let list = $state(structuredClone(notices));
</script>

<Page title="Notices" scenarios="09, 12">
  {#each list as n (n.id)}
    <Box title={n.kind}>
      <p>{n.text}</p>
      <p class="text-sm">{n.created_at}</p>
      {#if n.read_at}<p class="text-sm">Read</p>{:else}<Button onclick={() => (n.read_at = new Date().toISOString())}>Mark as read</Button>{/if}
    </Box>
  {/each}
</Page>
