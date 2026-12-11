<script lang="ts">
  import type { Snippet } from 'svelte';
  let { title = '', children }: { title?: string; children: Snippet } = $props();
</script>

<section class="space-y-2 border border-gray-400 p-3">
  {#if title}<h2 class="font-bold">{title}</h2>{/if}
  {@render children()}
</section>
