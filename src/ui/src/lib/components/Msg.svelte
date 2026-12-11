<script lang="ts">
  // Result of the last action. Announced to screen readers (scenario 10).
  import { ui } from '#lib/stub/db.svelte.ts';
</script>

<div role="status" aria-live="polite">
  {#if ui.message}<p class="mb-3 border-2 border-gray-800 p-2">{ui.message}</p>{/if}
</div>
