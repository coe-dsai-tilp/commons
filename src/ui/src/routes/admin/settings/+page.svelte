<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { say } from '#lib/stub/db.svelte.ts';
  import { settings } from './stub.ts';

  let list = $state(structuredClone(settings));

  // PUT /settings/{key} with If-Match
  function save(key: string, value: string) {
    try {
      JSON.parse(value);
      say(`200 ${key} saved and audited.`);
    } catch {
      say(`422 validation: ${key} needs a JSON value.`);
    }
  }
</script>

<Page title="Platform settings" scenarios="02, 04a">
  <Guard need="setting.update">
    {#each list as s (s.key)}
      <Box title={s.key}>
        <Input label="Value (JSON)" bind:value={s.value} />
        <Button onclick={() => save(s.key, s.value)}>Save</Button>
      </Box>
    {/each}
  </Guard>
</Page>
