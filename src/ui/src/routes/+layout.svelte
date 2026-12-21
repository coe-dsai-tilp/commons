<script lang="ts">
  import '../app.css';
  import { page } from '$app/state';
  import Msg from '#lib/components/Msg.svelte';
  import { can, db, forum, isStaff, me, ui } from '#lib/stub/db.svelte.ts';
  import { personas } from '#lib/stub/data.ts';

  let { children } = $props();

  // ?as=<persona> picks a persona, so a screen can be linked.
  const asked = page.url.searchParams.get('as');
  ui.persona = asked && personas.includes(asked) ? asked : (sessionStorage.getItem('persona') ?? 'visitor');
  $effect(() => sessionStorage.setItem('persona', ui.persona));
  $effect(() => {
    page.url.pathname;
    ui.message = '';
  });

  const unread = $derived((db.notices[ui.persona] ?? []).filter((n) => !n.read_at).length);

  // One menu group per role. A link shows only to a persona that may use it.
  type Link = readonly [string, string, boolean];
  const groups = $derived(
    (
      [
        ['Learn', [
          ['/', 'Catalogue', true],
          ['/me', 'My learning', !!me()],
          ['/me/notices', `Notices (${unread})`, !!me()]
        ]],
        ['Teach', [
          ['/staff/runs', 'Runs', isStaff()],
          ['/staff/courses', 'Courses', can('course.update')],
          ['/staff/question-banks', 'Question bank', can('qb.write')],
          ['/staff/roles', 'Roles', can('role.read')]
        ]],
        ['Administer', [
          ['/admin/users', 'Users', can('user.read')],
          ['/admin/audit', 'Audit', can('audit.read')],
          ['/admin/settings', 'Settings', can('setting.update')],
          ['/admin/incidents', 'Incidents', can('incident.manage') || can('user.suspend')]
        ]]
      ] as [string, Link[]][]
    )
      .map(([name, links]) => [name, links.filter((l) => l[2])] as const)
      .filter(([, links]) => links.length)
  );
</script>

<a class="sr-only focus:not-sr-only" href="#main">Skip to content</a>
<header class="border-b border-gray-500 p-3">
  <div class="flex flex-wrap items-center justify-between gap-3">
    <nav aria-label="Main" class="flex flex-wrap gap-x-6 gap-y-2">
      {#each groups as [name, links] (name)}
        <div class="flex flex-wrap items-center gap-3">
          <span class="text-sm text-gray-600">{name}:</span>
          {#each links as [href, label] (href)}
            <a class="underline aria-[current=page]:font-bold" {href} aria-current={page.url.pathname === href ? 'page' : undefined}>{label}</a>
          {/each}
          {#if name === 'Learn' && can('report.handle')}
            <a class="underline" href={forum.moderation}>Forum moderation (forum service)</a>
          {/if}
        </div>
      {/each}
    </nav>
    <nav aria-label="Account" class="flex flex-wrap items-center gap-3 text-sm">
      {#if me()}
        <span>Signed in as <strong>{me()?.display_name}</strong>{me()?.status !== 'active' ? ` (${me()?.status})` : ''}</span>
        <a class="underline" href="/me/profile">Profile</a>
        <a class="underline" href="/me/privacy">Privacy</a>
        <a class="underline" href={forum.grievance}>Complain to the Grievance Officer</a>
        <a class="underline" href="/signin">Switch account</a>
      {:else}
        <a class="underline" href="/signin">Sign in</a>
      {/if}
    </nav>
  </div>
  <label class="mt-2 block text-sm">
    Prototype persona
    <select class="border border-gray-500" bind:value={ui.persona}>
      {#each personas as p (p)}<option>{p}</option>{/each}
    </select>
  </label>
</header>
{#if me()?.status === 'suspended'}
  <p class="border-b border-gray-500 p-2 text-sm">Your account is suspended. You can read your notices and file or follow your own grievances.</p>
{:else if me()?.status === 'erasure_pending'}
  <p class="border-b border-gray-500 p-2 text-sm">Your account is being erased. It is suspended until then.</p>
{/if}
<main id="main" class="mx-auto max-w-4xl p-4">
  <Msg />
  {@render children()}
</main>
<!-- docs/forum/ui.md: the grievance link sits in the footer and the account menu. -->
<footer class="mt-8 border-t border-gray-500 p-3 text-sm">
  <a class="underline" href={forum.grievance}>Complain to the Grievance Officer</a>
</footer>
