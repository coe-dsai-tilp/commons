<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { say } from '#lib/stub/db.svelte.ts';
  import { versions } from './stub.ts';
</script>

<Page title="Question bank" scenarios="05, 14">
  <Guard need="qb.write">
    <Table caption="Question bank of Data literacy" head={['Version', 'Questions', 'Tags']}>
      {#each versions as b (b.version_no)}<tr><td>{b.version_no}</td><td>{b.questions}</td><td>{b.tags}</td></tr>{/each}
    </Table>
    <Box title="New version">
      <label class="block text-sm">Question archive <input type="file" accept=".zip" /></label>
      <p class="text-sm">A version never changes. Answer keys stay on the server.</p>
      <Button onclick={() => say('202 qb.build queued.')}>Upload</Button>
    </Box>
  </Guard>
</Page>
