<script lang="ts">
  import { goto } from '$app/navigation';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Button from '#lib/components/Button.svelte';
  import { db, ui } from '#lib/stub/db.svelte.ts';

  async function signIn(persona: string) {
    ui.persona = persona;
    // Only a local path is followed.
    const next = page.url.searchParams.get('next');
    const safe = next && /^\/(?![/\\])/.test(next) ? next : '/me';
    await goto(db.users[persona].onboarding.finished ? safe : '/onboarding');
  }
</script>

<Page title="Sign in" scenarios="01, 02">
  <p>Sign in goes to the OIDC provider. In this prototype, pick who comes back.</p>
  <div class="flex flex-wrap gap-2">
    {#each Object.values(db.users) as u (u.id)}
      <Button onclick={() => signIn(u.id)}>{u.id}: {u.display_name}</Button>
    {/each}
  </div>
</Page>
