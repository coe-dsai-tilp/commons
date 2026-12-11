<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Check from '#lib/components/Check.svelte';
  import Input from '#lib/components/Input.svelte';
  import { me, say } from '#lib/stub/db.svelte.ts';

  let extraTime = $state(!!me()?.meta.extra_time);
  let textOnly = $state(!!me()?.meta.text_only);
  let roll = $state('');
  let apaar = $state('');

  // PATCH /users/me
  function save() {
    const u = me();
    if (u) u.meta = { ...u.meta, extra_time: extraTime, text_only: textOnly };
    say('Saved.');
  }
</script>

<Page title="Profile" scenarios="02, 06, 10">
  {#if me()}
    <Box title="Identity (locked)">
      <p>{me()?.legal_name}, born {me()?.date_of_birth ?? 'not set'}</p>
      <p>{me()?.email}</p>
      <p class="text-sm">Wrong? Ask a platform administrator for a correction, with evidence.</p>
    </Box>
    <Box title="Accessibility">
      <Check label="I need extra time on timed items" bind:checked={extraTime} />
      <Check label="Prefer text only and audio-only downloads" bind:checked={textOnly} />
      <p class="text-sm">Used only to deliver the service. Erased with your account.</p>
      <Button onclick={save}>Save</Button>
    </Box>
    <Box title="Institution verification (future)">
      <p class="text-sm">Today the check is your email address. Linking to an HEI is not built.</p>
      <Input label="Roll number" bind:value={roll} />
      <Input label="APAAR / ABC ID (optional)" bind:value={apaar} />
      <Button onclick={() => say('Future: a pending verification would be sent to the HEI.')}>Request verification</Button>
    </Box>
  {/if}
</Page>
