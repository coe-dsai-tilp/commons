<script lang="ts">
  import type { Snippet } from 'svelte';
  let { caption, head, children }: { caption: string; head: string[]; children: Snippet } = $props();
</script>

<div class="overflow-x-auto">
  <table class="w-full border border-gray-400 text-left text-sm [&_td]:border [&_td]:border-gray-300 [&_td]:p-1 [&_th]:border [&_th]:border-gray-300 [&_th]:p-1">
    <caption class="sr-only">{caption}</caption>
    <thead class="bg-gray-100"><tr>{#each head as h (h)}<th scope="col">{h}</th>{/each}</tr></thead>
    <tbody>{@render children()}</tbody>
  </table>
</div>
