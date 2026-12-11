<script lang="ts">
  // Hides a screen from a persona without the permission. The API enforces the real rule.
  import type { Snippet } from 'svelte';
  import { can, ui } from '#lib/stub/db.svelte.ts';
  let { need, children }: { need: string; children: Snippet } = $props();
</script>

{#if can(need)}
  {@render children()}
{:else}
  <p class="border border-gray-400 p-3">403 forbidden. {ui.persona} does not hold <code>{need}</code>. Change the persona in the header.</p>
{/if}
