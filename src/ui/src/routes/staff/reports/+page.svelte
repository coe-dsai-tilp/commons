<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { say } from '#lib/stub/db.svelte.ts';
  import { reports } from './stub.ts';

  let list = $state(structuredClone(reports));

  function close(id: string, post: string, status: string) {
    const r = list.find((x) => x.id === id);
    if (!r) return;
    if (!r.resolution.trim()) return say('A resolution is required to close.');
    r.status = status;
    r.post_status = post;
    say('Closed. The poster and the reporter are told.');
  }
</script>

<Page title="Reports" scenarios="07">
  <Guard need="report.handle">
    <p class="text-sm">Forum service screen: reports on posts only. Content problem reports go to authors and grievances to the Grievance Officer, as private threads. Those two staff screens are not prototyped.</p>
    {#each list as r (r.id)}
      <Box title="{r.reason}: {r.title}">
        <p>{r.body}</p>
        <p class="text-sm">Report {r.status}. Post {r.post_status}. Due {r.due_at}.</p>
        {#if r.status === 'open'}
          <Input label="Resolution" bind:value={r.resolution} />
          <div class="flex flex-wrap gap-2">
            <Button onclick={() => close(r.id, 'hidden', 'actioned')}>Hide post</Button>
            <Button onclick={() => close(r.id, 'removed', 'actioned')}>Remove post</Button>
            <Button onclick={() => close(r.id, 'visible', 'dismissed')}>Keep and dismiss</Button>
          </div>
        {:else}
          <p>{r.resolution}</p>
        {/if}
      </Box>
    {/each}
  </Guard>
</Page>
