<script lang="ts">
  import type { Snippet } from 'svelte';
  import type { HTMLButtonAttributes } from 'svelte/elements';
  let { children, ...rest }: HTMLButtonAttributes & { children: Snippet } = $props();
</script>

<button type="button" class="border border-gray-700 bg-gray-200 px-3 py-1 disabled:opacity-50" {...rest}>{@render children()}</button>
