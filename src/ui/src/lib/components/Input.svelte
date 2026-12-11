<script lang="ts">
  import type { HTMLInputAttributes } from 'svelte/elements';
  let { label, value = $bindable(''), ...rest }: HTMLInputAttributes & { label: string } = $props();
</script>

<label class="block">
  <span class="block text-sm">{label}</span>
  <input class="w-full max-w-md border border-gray-500 px-2 py-1" bind:value {...rest} />
</label>
