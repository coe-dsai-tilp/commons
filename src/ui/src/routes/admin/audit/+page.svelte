<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Input from '#lib/components/Input.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { names } from '#lib/stub/db.svelte.ts';
  import { events } from './stub.ts';

  let q = $state('');
  // One POST /users/lookup for the page. Without user.read or role.read, ids stay.
  const who = $derived(names(events.flatMap((e) => (e.actor ? [e.actor.id] : []))));
  const actor = (id?: string) => (id ? (who.get(id) ?? id) : 'system');
  const list = $derived(events.filter((e) => `${e.action} ${e.actor?.id ?? ''} ${actor(e.actor?.id)}`.toLowerCase().includes(q.toLowerCase())));
</script>

<Page title="Audit events" scenarios="09, 12">
  <Guard need="audit.read">
    <Input label="Filter by action or actor" type="search" bind:value={q} />
    <Table caption="Audit events, newest first" head={['When (IST)', 'Action', 'Actor', 'Object', 'IP', 'Detail']}>
      {#each list as e (e.id)}
        <tr><td>{e.occurred_at}</td><td>{e.action}</td><td>{actor(e.actor?.id)}</td><td>{e.object?.type ?? '-'}</td><td>{e.client_ip ?? '-'}</td><td>{JSON.stringify(e.detail)}</td></tr>
      {/each}
    </Table>
  </Guard>
</Page>
