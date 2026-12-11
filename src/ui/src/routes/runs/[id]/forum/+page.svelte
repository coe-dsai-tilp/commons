<script lang="ts">
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import { isEnrolled, say } from '#lib/stub/db.svelte.ts';
  import { posts } from './stub.ts';

  const runId = $derived(page.params.id ?? '');
  let reporting = $state('');
  let reason = $state('abuse');
  let body = $state('');
</script>

<Page title="Forum" scenarios="07, 13">
  <p class="text-sm">The forum is a separate service. This is its intended shape.</p>
  {#each posts as p (p.id)}
    <Box title={p.title}>
      <p>{p.body}</p>
      <p class="text-sm">{p.author}</p>
      {#if reporting === p.id}
        <Select label="Reason" options={['abuse', 'copyright', 'privacy', 'other']} bind:value={reason} />
        <Button onclick={() => { say(`Report filed (${reason}). Moderators are told.`); reporting = ''; }}>Send report</Button>
      {:else}
        <Button onclick={() => (reporting = p.id)}>Report this post</Button>
      {/if}
    </Box>
  {/each}
  {#if isEnrolled(runId)}
    <Input label="New post" bind:value={body} />
    <Button onclick={() => { say('Posted.'); body = ''; }}>Post</Button>
  {:else}
    <p>Only learners post. <a class="underline" href="/runs/{runId}/enrol">Enrol</a></p>
  {/if}
</Page>
