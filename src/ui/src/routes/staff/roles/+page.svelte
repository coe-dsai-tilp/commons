<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Table from '#lib/components/Table.svelte';
  import Guard from '#lib/components/Guard.svelte';
  import { can, db, names, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';

  const grants = $derived(db.grants);
  const who = $derived(names(grants.map((g) => g.user.id)));
  let email = $state('');
  let found = $state<{ id: string; name: string | null }>();
  let role = $state('author');
  let scope = $state('course a3f');
  let reason = $state('');

  // POST /users/search, exact email
  function search() {
    const u = Object.values(db.users).find((x) => x.email === email.trim());
    found = u && { id: u.id, name: u.legal_name };
    say(u ? `Found ${u.legal_name}.` : 'No user has that email.');
  }
  // POST /role-grants
  function grant() {
    if (!found) return say('Find a user first.');
    if (!can(`role.grant:${role}`)) return say(`403 forbidden: you lack role.grant:${role}.`);
    grants.push({ id: `g${grants.length + 1}`, user: { id: found.id }, role, scope, valid_from: now, valid_to: null });
    say('201 granted.');
  }
  // POST /role-grants/{id}/end
  function end(id: string) {
    const g = grants.find((x) => x.id === id);
    if (!g) return;
    if (!can(`role.grant:${g.role}`) && !can('course.create')) return say(`403 forbidden: you lack role.grant:${g.role}.`);
    if (!reason.trim()) return say('422 validation: a reason is required.');
    g.valid_to = now;
    say('Grant ended. It is not deleted.');
  }
  const roles = $derived(can('course.create') ? ['author', 'course_moderator', 'learner', 'forum_moderator', 'repo_reader', 'log_auditor', 'org_admin'] : ['author', 'learner']);
</script>

<Page title="Role grants" scenarios="13, 14">
  <Guard need="role.read">
    <Box title="Grant a role">
      <Input label="User's exact email" type="email" bind:value={email} placeholder="author@students.example.ac.in" />
      <Button onclick={search}>Find</Button>
      {#if found}<p>Selected: {found.name}</p>{/if}
      <Select label="Role" options={roles} bind:value={role} />
      <Select label="Scope" options={['org Example HEI', 'course a3f', 'run a3f-0b3', 'run a3f-0b4']} bind:value={scope} />
      <Button onclick={grant}>Grant</Button>
    </Box>
    <Input label="Reason for ending a grant" bind:value={reason} />
    <Table caption="Grants" head={['User', 'Role', 'Scope', 'From', 'Until']}>
      {#each grants as g (g.id)}
        <tr>
          <td>{who.get(g.user.id) ?? g.user.id}</td><td>{g.role}</td><td>{g.scope}</td><td>{g.valid_from}</td>
          <td>{#if g.valid_to}{g.valid_to}{:else}<Button onclick={() => end(g.id)}>End</Button>{/if}</td>
        </tr>
      {/each}
    </Table>
  </Guard>
</Page>
