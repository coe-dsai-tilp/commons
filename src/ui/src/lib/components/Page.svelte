<script lang="ts">
  import type { Snippet } from 'svelte';
  let { title, scenarios = '', children }: { title: string; scenarios?: string; children: Snippet } = $props();
</script>

<svelte:head><title>{title}</title></svelte:head>
<h1 class="text-2xl font-bold">{title}</h1>
{#if scenarios}<p class="mb-4 text-sm text-gray-600">Scenarios {scenarios}</p>{/if}
<div class="space-y-4">{@render children()}</div>
