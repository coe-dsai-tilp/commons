<script lang="ts">
  import { error } from '@sveltejs/kit';
  import { page } from '$app/state';
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import { courseOf, enrolmentFor, findRun, hidden, isEnrolled, isStaff, me, readable, say } from '#lib/stub/db.svelte.ts';
  import { items } from '#lib/stub/data.ts';

  const run = $derived(findRun(page.params.id ?? '') ?? error(404, 'No such run'));
  const all = $derived(items(run.code).filter((i) => !i.flags.hidden));
  const modules = $derived([...new Set(all.map((i) => i.module))]);
</script>

<Page title="{courseOf(run).title}: {run.name}" scenarios="01, 10, 11, 12, 13">
  {#if hidden(run) && !isStaff()}
    <p>{run.status === 'suspended' ? 'This run is paused.' : '404 not found.'}</p>
  {:else}
    <Box title="About this run">
      <dl class="grid grid-cols-[max-content_1fr] gap-x-4 text-sm">
        <dt>Status</dt><dd>{run.status}</dd>
        <dt>Starts</dt><dd>{run.starts_at ?? 'not set'}</dd>
        <dt>Ends</dt><dd>{run.ends_at ?? 'self-paced'}</dd>
        <dt>Enrolment</dt><dd>{run.enrol_opens_at} to {run.enrol_closes_at}</dd>
        <dt>Language</dt><dd>{String(run.meta?.language ?? 'en')}</dd>
        <dt>Certificate</dt><dd>Pass mark {String(run.certificate_rules?.pass_mark ?? 'none')}. All items done.</dd>
        <dt>Access</dt><dd>{run.access_mode}{run.access_audience ? `, ${run.access_audience}` : ''}</dd>
      </dl>
      {#if isEnrolled(run.id)}
        <p>You are enrolled. <a class="underline" href="/me/enrolments/{enrolmentFor(run.id)?.id}">See progress</a></p>
      {:else if !me()}
        <p><a class="underline" href="/signin?next=/runs/{run.id}/enrol">Sign in to enrol</a></p>
      {:else}
        <p><a class="underline" href="/runs/{run.id}/enrol">Enrol in this run</a></p>
      {/if}
      <p><a class="underline" href="/runs/{run.id}/forum">Forum</a>{#if isStaff()} | <a class="underline" href="/staff/runs/{run.id}">Manage</a>{/if}</p>
    </Box>
    {#each modules as m (m)}
      <Box title={m}>
        <ul class="space-y-1">
          {#each all.filter((i) => i.module === m) as i (i.item_id)}
            {@const r = readable(run, i)}
            <li>
              {#if r.ok}<a class="underline" href="/runs/{run.id}/items/{i.item_id}">{i.title}</a>{:else}<span>{i.title}</span>{/if}
              <span class="text-sm text-gray-600">({i.kind}; {r.why})</span>
            </li>
          {/each}
        </ul>
      </Box>
    {/each}
    <Button onclick={() => say('Reported. The authors of this run are told.')}>Report an accessibility problem</Button>
  {/if}
</Page>
