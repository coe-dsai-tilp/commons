<script lang="ts">
  let { label, checked = $bindable(false) }: { label: string; checked?: boolean } = $props();
</script>

<label class="flex gap-2"><input type="checkbox" bind:checked /> <span>{label}</span></label>
