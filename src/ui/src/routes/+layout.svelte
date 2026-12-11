<script lang="ts">
  import '../app.css';
  import { page } from '$app/state';
  import Msg from '#lib/components/Msg.svelte';
  import { can, isStaff, me, ui } from '#lib/stub/db.svelte.ts';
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

  const links = $derived(
    (
      [
        ['/', 'Catalogue', true],
        ['/me', 'My learning', !!me()],
        ['/me/profile', 'Profile', !!me()],
        ['/me/privacy', 'Privacy', !!me()],
        ['/me/notices', 'Notices', !!me()],
        ['/staff/runs', 'Staff runs', isStaff()],
        ['/staff/courses', 'Courses', can('course.create')],
        ['/staff/question-banks', 'Question banks', can('qb.write')],
        ['/staff/roles', 'Roles', can('role.read')],
        ['/staff/reports', 'Reports', can('report.handle')],
        ['/admin/users', 'Users', can('user.read')],
        ['/admin/audit', 'Audit', can('audit.read')],
        ['/admin/settings', 'Settings', can('setting.update')],
        ['/admin/incidents', 'Incidents', can('incident.manage') || can('user.suspend')],
        ['/signin', me() ? 'Account switch' : 'Sign in', true]
      ] as const
    ).filter((l) => l[2])
  );
</script>

<a class="sr-only focus:not-sr-only" href="#main">Skip to content</a>
<header class="border-b border-gray-500 p-3">
  <nav aria-label="Main" class="flex flex-wrap gap-3">
    {#each links as [href, label] (href)}
      <a class="underline aria-[current=page]:font-bold" {href} aria-current={page.url.pathname === href ? 'page' : undefined}>{label}</a>
    {/each}
  </nav>
  <label class="mt-2 block text-sm">
    Prototype persona
    <select class="border border-gray-500" bind:value={ui.persona}>
      {#each personas as p (p)}<option>{p}</option>{/each}
    </select>
  </label>
</header>
<main id="main" class="mx-auto max-w-4xl p-4">
  <Msg />
  {@render children()}
</main>
