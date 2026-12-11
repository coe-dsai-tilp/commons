<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';

  let serial = $state('');
  let result = $state('');
</script>

<Page title="Verify a certificate (future)" scenarios="05">
  <p class="text-sm">Public verification is not built. This shows the intended answer.</p>
  <Input label="Serial number" bind:value={serial} placeholder="CMN-2026-000042" />
  <Button onclick={() => (result = serial.trim() === 'CMN-2026-000042' ? 'Valid. Asha Verma, Data literacy, T3: self-paced, 2026-12-11.' : 'No certificate with that serial.')}>Check</Button>
  <p role="status">{result}</p>
</Page>
