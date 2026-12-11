<script lang="ts">
  let { label, options, value = $bindable('') }: { label: string; options: string[]; value?: string } = $props();
</script>

<label class="block">
  <span class="block text-sm">{label}</span>
  <select class="border border-gray-500 px-2 py-1" bind:value>
    {#each options as o (o)}<option value={o}>{o || '(any)'}</option>{/each}
  </select>
</label>
