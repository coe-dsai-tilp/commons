<script lang="ts">
  import Page from '#lib/components/Page.svelte';
  import Box from '#lib/components/Box.svelte';
  import Button from '#lib/components/Button.svelte';
  import Input from '#lib/components/Input.svelte';
  import Select from '#lib/components/Select.svelte';
  import Check from '#lib/components/Check.svelte';
  import { me, say } from '#lib/stub/db.svelte.ts';
  import { now } from '#lib/stub/data.ts';

  let step = $state(1);
  let language = $state('English');
  let core = $state(false);
  let marketing = $state(false);
  let dob = $state('');
  let apaar = $state('');

  const minor = (d: string) => d > `${Number(now.slice(0, 4)) - 18}${now.slice(4, 10)}`;

  function details() {
    // A 12 digit number looks like a UIDAI number. It is never stored (scenario 02).
    if (/^\d{4}\s?\d{4}\s?\d{4}$/.test(apaar.trim())) return say('422 validation: do not enter an Aadhaar number. It is not stored.');
    if (!dob) return say('422 validation: date of birth is required.');
    say('');
    step = 3;
  }

  // POST /users/me/onboarding
  function confirm() {
    const u = me();
    if (!u) return;
    u.date_of_birth = dob;
    u.is_minor = minor(dob);
    u.apaar_abc_id = apaar || null;
    u.onboarding = { ...u.onboarding, finished: true, finished_at: now };
    step = 4;
  }
</script>

<Page title="On-boarding" scenarios="02, 03">
  {#if !me()}
    <p><a class="underline" href="/signin">Sign in first</a></p>
  {:else if me()?.onboarding.finished && step < 4}
    <p>On-boarding is done. <a class="underline" href="/me/profile">See your profile</a></p>
  {:else}
    <p>Step {Math.min(step, 3)} of 3. Window ends {me()?.onboarding.ends_at}.</p>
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
        <Input label="APAAR / ABC ID (optional)" bind:value={apaar} />
        <Button onclick={details}>Continue</Button>
      </Box>
    {:else if step === 3}
      <Box title="Check before this locks">
        <p>Name: {me()?.legal_name}. Date of birth: {dob}.</p>
        <p>These lock when the window closes. A later change needs an administrator.</p>
        {#if minor(dob)}<p>You are under 18. Guardian consent is not built yet, so you cannot enrol.</p>{/if}
        <div class="flex gap-2"><Button onclick={() => (step = 2)}>Back</Button><Button onclick={confirm}>Confirm</Button></div>
      </Box>
    {:else}
      <p>Done. <a class="underline" href="/">Browse the catalogue</a></p>
    {/if}
  {/if}
</Page>
