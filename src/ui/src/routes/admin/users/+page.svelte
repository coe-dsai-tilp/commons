<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { can, db, say } from '#lib/stub/db.svelte.ts';

  let id = $state('learner');
  let reason = $state('');
  let name = $state('');
  const user = $derived(db.users[id]);

  // POST /users/{id}/suspend, /unsuspend
  function toggle() {
    if (!reason.trim()) return say('422 validation: a reason is required.');
    if (user.status !== 'active' && user.status !== 'suspended') return say('409 invalid-transition.');
    user.status = user.status === 'active' ? 'suspended' : 'active';
    say(`200 user is ${user.status}.`);
    reason = '';
  }
  // POST /users/{id}/identity-correction
  function correct() {
    if (!reason.trim() || !name.trim()) return say('422 validation: a new name and a reason are required.');
    user.legal_name = name;
    say('200 corrected. Old and new values are audited.');
    reason = name = '';
  }
</script>

<Page title="Users" scenarios="02, 08, 09">
  <Guard need="user.read">
    <Select label="User" options={Object.keys(db.users)} bind:value={id} />
    <Box title="{user.display_name} ({user.legal_name ?? 'no legal name yet'})">
      <dl class="grid grid-cols-[max-content_1fr] gap-x-4 text-sm">
        <dt>Email</dt><dd>{user.email}</dd>
        <dt>Born</dt><dd>{user.date_of_birth ?? 'not set'}{user.is_minor ? ' (minor)' : ''}</dd>
        {#if user.is_minor}<dt>Guardian</dt><dd>{user.guardian_email}</dd>{/if}
        <dt>Status</dt><dd>{user.status}</dd>
      </dl>
      {#if user.status === 'erasure_pending'}<p class="text-sm">Erasure pending. It can be stopped only within the grace period, by hand (docs/sop-erasure-cancel.md).</p>{/if}
    </Box>
    {#if can('user.suspend')}
      <Input label="Reason" bind:value={reason} />
      <Button onclick={toggle}>{user.status === 'suspended' ? 'Unsuspend' : 'Suspend'}</Button>
      <Box title="Correct locked identity">
        <Input label="New legal name" bind:value={name} />
        <Button onclick={correct}>Correct</Button>
      </Box>
    {/if}
  </Guard>
</Page>
