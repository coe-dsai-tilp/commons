<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Input from '#lib/components/Input.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { events } from './stub.ts';

  let q = $state('');
  const list = $derived(events.filter((e) => `${e.action} ${e.actor?.id ?? 'system'}`.toLowerCase().includes(q.toLowerCase())));
</script>

<Page title="Audit events" scenarios="09, 12">
  <Guard need="audit.read">
    <Input label="Filter by action or actor" type="search" bind:value={q} />
    <Table caption="Audit events, newest first" head={['When (IST)', 'Action', 'Actor', 'Object', 'IP', 'Detail']}>
      {#each list as e (e.id)}
        <tr><td>{e.occurred_at}</td><td>{e.action}</td><td>{e.actor?.id ?? 'system'}</td><td>{e.object?.type ?? '-'}</td><td>{e.client_ip ?? '-'}</td><td>{JSON.stringify(e.detail)}</td></tr>
      {/each}
    </Table>
  </Guard>
</Page>
