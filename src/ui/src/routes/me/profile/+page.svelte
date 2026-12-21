<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Check from '#lib/components/Check.svelte';
  import Input from '#lib/components/Input.svelte';
  import { me, say } from '#lib/stub/db.svelte.ts';
  import { validName } from '#lib/stub/names.ts';

  let shown = $state(me()?.display_name ?? '');
  let extraTime = $state(!!me()?.meta.extra_time);
  let textOnly = $state(!!me()?.meta.text_only);
  let roll = $state('');
  let apaar = $state('');

  // PATCH /users/me: display_name (never empty) and meta.
  function saveName() {
    const why = validName(shown);
    if (why) return say(`422 validation: ${why}`);
    const u = me();
    if (u) u.display_name = shown.trim();
    say('200 saved. Others now see this name.');
  }
  function saveAccess() {
    const u = me();
    if (u) u.meta = { ...u.meta, extra_time: extraTime, text_only: textOnly };
    say('200 saved.');
  }
</script>

<Page title="Profile" scenarios="02, 06, 10">
  {#if me()}
    <Box title="Display name">
      <p class="text-sm">Shown to other learners and staff. It cannot be empty.</p>
      <Input label="Display name" bind:value={shown} />
      <Button onclick={saveName}>Save name</Button>
    </Box>
    <Box title="Identity (locked)">
      <dl class="grid grid-cols-[max-content_1fr] gap-x-4">
        <dt>Legal name</dt><dd>{me()?.legal_name ?? 'not set'}</dd>
        <dt>Date of birth</dt><dd>{me()?.date_of_birth ?? 'not set'}</dd>
        <dt>Email</dt><dd>{me()?.email}</dd>
        {#if me()?.is_minor}<dt>Guardian's email</dt><dd>{me()?.guardian_email}</dd>{/if}
      </dl>
      <p class="text-sm">Wrong? Ask a platform administrator for a correction, with evidence.</p>
    </Box>
    <Box title="Accessibility">
      <Check label="I need extra time on timed items" bind:checked={extraTime} />
      <Check label="Prefer text only and audio-only downloads" bind:checked={textOnly} />
      <p class="text-sm">Used only to deliver the service. Erased with your account.</p>
      <Button onclick={saveAccess}>Save</Button>
    </Box>
    <Box title="Institution verification (future)">
      <p class="text-sm">Today the check is your email address. Linking to an HEI is not built.</p>
      <Input label="Roll number" bind:value={roll} />
      <Input label="APAAR / ABC ID (optional)" bind:value={apaar} />
      <Button onclick={() => say('Future: a pending verification would be sent to the HEI.')}>Request verification</Button>
    </Box>
  {/if}
</Page>
