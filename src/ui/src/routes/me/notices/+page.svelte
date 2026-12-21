<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import { db, ui } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';

  // GET /users/me/notices, newest first. Kinds: consent, run, account, incident, forum.
  const list = $derived(db.notices[ui.persona] ?? []);
</script>

<Page title="Notices" scenarios="09, 12">
  {#each list as n (n.id)}
    <Box title="{n.kind}{n.read_at ? '' : ' (unread)'}">
      <p>{n.text}</p>
      <p class="text-sm">{n.created_at}</p>
      {#if n.link}<p><a class="underline" href={n.link}>Read more</a></p>{/if}
      <!-- POST /users/me/notices/{id}/read -->
      {#if !n.read_at}<Button onclick={() => (n.read_at = now)}>Mark as read</Button>{/if}
    </Box>
  {:else}
    <p>No notices.</p>
  {/each}
</Page>
