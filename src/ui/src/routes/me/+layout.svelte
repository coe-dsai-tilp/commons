<script lang="ts">
  import { me } from '#lib/stub/db.svelte.ts';
  let { children } = $props();
</script>

{#if me()}
  {@render children()}
{:else}
  <p class="border border-gray-400 p-3">401 unauthenticated. <a class="underline" href="/signin">Sign in</a></p>
{/if}
