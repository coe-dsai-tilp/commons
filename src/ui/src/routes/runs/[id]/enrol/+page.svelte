<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { goto } from '$app/navigation';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Select from '#lib/components/Select.svelte';
  import { enrol, findRun, isEnrolled, me, say } from '#lib/stub/db.svelte.ts';
  import { notice } from './stub.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  let language = $state('English');

  async function accept() {
    if (enrol(run)) await goto(`/runs/${run.id}`);
  }
</script>

<Page title="Enrol: {run.name}" scenarios="01, 03, 13">
  {#if isEnrolled(run.id)}
    <p>Already enrolled. <a class="underline" href="/runs/{run.id}">Open the run</a></p>
  {:else}
    <Select label="Notice language" options={['English', 'Hindi']} bind:value={language} />
    <Box title="What this run collects">
      <p>{notice.text[language as 'English' | 'Hindi']}</p>
      <p class="text-sm break-all">Version {notice.notice_version}<br />SHA-256 {notice.notice_sha256}</p>
    </Box>
    {#if me()?.is_minor}<p>You are under 18. Your guardian ({me()?.guardian_email}) gets an email naming this run when you enrol.</p>{/if}
    <div class="flex gap-2">
      <Button onclick={accept}>Accept and enrol</Button>
      <Button onclick={() => say('Declined. Only the decline is recorded. No enrolment.')}>Decline</Button>
    </div>
    <p><a class="underline" href="/courses/{run.course.short}">Other runs of this course</a></p>
  {/if}
</Page>
