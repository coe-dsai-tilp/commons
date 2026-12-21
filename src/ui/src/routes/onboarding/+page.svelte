<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Check from '#lib/components/Check.svelte';
  import { me, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';
  import { suggest, validName } from '#lib/stub/names.ts';

  const steps = ['Privacy notice', 'Your details', 'Your display name', 'Check and confirm'];
  let step = $state(1);
  let language = $state('English');
  let core = $state(false);
  let marketing = $state(false);
  let dob = $state('');
  let apaar = $state('');
  let guardian = $state('');
  let shown = $state(me()?.display_name ?? '');
  let options = $state(suggest(me()?.legal_name ?? '', 0));
  let round = 0;

  const minor = (d: string) => !!d && d > `${Number(now.slice(0, 4)) - 18}${now.slice(4, 10)}`;

  function details() {
    // A 12 digit number looks like a UIDAI number. It is never stored (scenario 02).
    if (/^\d{4}\s?\d{4}\s?\d{4}$/.test(apaar.trim())) return say('422 validation: do not enter an Aadhaar number. It is not stored.');
    if (!dob) return say('422 validation: date of birth is required.');
    // A minor's on-boarding also takes guardian_email (api.md flow 1, step 6).
    if (minor(dob) && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(guardian.trim())) return say("422 validation: a guardian's email is required for learners under 18.");
    say('');
    step = 3;
  }

  // GET /users/me/display-name-suggestions
  function shuffle() {
    options = suggest(me()?.legal_name ?? '', ++round);
  }
  function pickName() {
    const why = validName(shown);
    if (why) return say(`422 validation: ${why}`);
    say('');
    step = 4;
  }

  // POST /users/me/onboarding
  function confirm() {
    const u = me();
    if (!u) return;
    u.date_of_birth = dob;
    u.is_minor = minor(dob);
    u.guardian_email = u.is_minor ? guardian.trim() : null;
    u.apaar_abc_id = apaar || null;
    u.display_name = shown.trim();
    u.onboarding = { ...u.onboarding, finished: true, finished_at: now };
    step = 5;
  }
</script>

<Page title="On-boarding" scenarios="02, 03">
  {#if !me()}
    <p><a class="underline" href="/signin">Sign in first</a></p>
  {:else if me()?.onboarding.finished && step < 5}
    <p>On-boarding is done. <a class="underline" href="/me/profile">See your profile</a></p>
  {:else}
    {#if step < 5}
      <ol class="flex flex-wrap gap-4 text-sm" aria-label="Steps">
        {#each steps as s, i (s)}<li aria-current={step === i + 1 ? 'step' : undefined} class="aria-[current=step]:font-bold">{i + 1}. {s}</li>{/each}
      </ol>
      <p class="text-sm">The window to change your details ends {me()?.onboarding.ends_at}.</p>
    {/if}
    {#if step === 1}
      <Box title="Privacy notice">
        <Select label="Language" options={['English', 'Hindi']} bind:value={language} />
        <p>{language === 'English' ? 'We hold your name, email and date of birth to run your account.' : '[Hindi text of the notice goes here.]'}</p>
        <p class="text-sm break-all">Version https://forge.example/privacy/raw/commit/4f1c9e2/notice.md, SHA-256 {'a'.repeat(64)}</p>
        <Check label="I consent to processing for using the platform (required)" bind:checked={core} />
        <Check label="Send me news about other courses (optional)" bind:checked={marketing} />
        <Button disabled={!core} onclick={() => (step = 2)}>Continue</Button>
      </Box>
    {:else if step === 2}
      <Box title="Your details">
        <p>Name from your sign-in provider: <strong>{me()?.legal_name}</strong></p>
        <p>Email: {me()?.email} (matches the allowed pattern)</p>
        <Input label="Date of birth" type="date" bind:value={dob} />
        {#if minor(dob)}
          <Input label="Guardian's email (required, you are under 18)" type="email" bind:value={guardian} />
          <p class="text-sm">You may enrol. Your guardian gets an email naming each run you join.</p>
        {/if}
        <Input label="APAAR / ABC ID (optional)" bind:value={apaar} />
        <div class="flex gap-2"><Button onclick={() => (step = 1)}>Back</Button><Button onclick={details}>Continue</Button></div>
      </Box>
    {:else if step === 3}
      <Box title="Your display name">
        <p class="text-sm">Other learners and staff see this name, not your legal name. You can change it later.</p>
        <fieldset class="space-y-1">
          <legend class="text-sm">Pick one</legend>
          {#each options as o (o)}
            <label class="flex gap-2"><input type="radio" name="display" value={o} bind:group={shown} /> {o}</label>
          {/each}
        </fieldset>
        <Button onclick={shuffle}>Shuffle suggestions</Button>
        <Input label="Or type your own (1 to 64 characters, at least one letter)" bind:value={shown} />
        <div class="flex gap-2"><Button onclick={() => (step = 2)}>Back</Button><Button onclick={pickName}>Continue</Button></div>
      </Box>
    {:else if step === 4}
      <Box title="Check and confirm">
        <dl class="grid grid-cols-[max-content_1fr] gap-x-4">
          <dt>Legal name</dt><dd>{me()?.legal_name} (locks when the window closes)</dd>
          <dt>Date of birth</dt><dd>{dob} (locks when the window closes)</dd>
          {#if minor(dob)}<dt>Guardian's email</dt><dd>{guardian}</dd>{/if}
          <dt>Display name</dt><dd>{shown} (you can change it any time)</dd>
          <dt>APAAR / ABC ID</dt><dd>{apaar || 'not given'}</dd>
        </dl>
        <p class="text-sm">A later change to a locked field needs an administrator.</p>
        <div class="flex gap-2"><Button onclick={() => (step = 3)}>Back</Button><Button onclick={confirm}>Confirm</Button></div>
      </Box>
    {:else}
      <p>Done, {shown}. <a class="underline" href="/">Browse the catalogue</a></p>
    {/if}
  {/if}
</Page>
