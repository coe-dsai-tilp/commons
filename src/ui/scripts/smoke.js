// Serves the build and renders every route in headless Chromium.
import { spawn, execFile } from 'node:child_process';
import { promisify } from 'node:util';

const run = promisify(execFile);
const port = 4399;
const base = `http://localhost:${port}`;
const chromium = process.env.CHROMIUM ?? 'chromium';

// [path, persona, text that must be on the screen]
const routes = [
  ['/', 'visitor', 'Open Data literacy'],
  ['/courses/data-literacy', 'visitor', 'Archive'],
  ['/runs/run-t1', 'visitor', 'Reading a chart'],
  ['/runs/run-t4', 'visitor', '404 not found'],
  ['/runs/run-t2/enrol', 'learner', 'Accept and enrol'],
  ['/runs/run-t2/items/a3f-0b3-01', 'visitor', 'Transcript'],
  ['/runs/run-t3/items/a3f-0b4-02', 'visitor', 'Enrol to read'],
  ['/runs/run-t3', 'learner', 'forum.example/runs/a3f-0b4/discussions'],
  ['/runs/run-t2/items/a3f-0b3-01', 'learner', 'report-problem?run=a3f-0b3&amp;item=a3f-0b3-01'],
  ['/', 'learner', 'forum.example/grievances/new'],
  ['/me/notices', 'suspended', 'You may still file a grievance'],
  ['/onboarding', 'newuser', 'Your display name'],
  ['/signin', 'visitor', 'OIDC provider'],
  ['/onboarding', 'newuser', 'Privacy notice'],
  ['/me', 'learner', 'T3: self-paced'],
  ['/me', 'learner', 'Completed (1)'],
  ['/me', 'learner', 'Certified (0)'],
  ['/me', 'visitor', '401 unauthenticated'],
  ['/me/enrolments/enr-1', 'learner', 'Mark complete'],
  ['/me/profile', 'learner', 'Accessibility'],
  ['/me/privacy', 'learner', 'You cannot cancel it from your account'],
  ['/me/notices', 'learner', 'Mark as read'],
  ['/staff/runs', 'author', 'New run of'],
  ['/staff/runs', 'visitor', '403 forbidden'],
  ['/staff/runs/run-t5', 'moderator', 'Send back to draft'],
  ['/staff/runs/run-t3', 'author', 'Date history'],
  ['/staff/runs', 'moderator', 'Waiting for approval'],
  ['/staff/courses', 'author', 'No current run'],
  ['/staff/runs/run-t2/revisions', 'author', 'Upload a ZIP'],
  ['/staff/courses', 'org_admin', 'Create course'],
  ['/staff/question-banks', 'author', 'New version'],
  ['/staff/roles', 'org_admin', 'Grant a role'],
  ['/staff/roles', 'author', 'Friendly Farid'],
  ['/staff/roles', 'org_admin', 'Friendly Farid (Farid Khan)'],
  ['/', 'forum_moderator', 'Forum moderation (forum service)'],
  ['/admin/users', 'platform_admin', 'Correct locked identity'],
  ['/admin/audit', 'log_auditor', '<td>org_admin</td>'],
  ['/admin/audit', 'privacy_officer', 'Jolly Joseph (Joseph Mathew)'],
  ['/admin/settings', 'platform_admin', 'erasure_grace_period'],
  ['/admin/incidents', 'privacy_officer', 'Runbook'],
  ['/verify', 'visitor', 'Serial number']
];

const server = spawn('node_modules/.bin/vite', ['preview', '--port', String(port), '--strictPort'], { stdio: 'ignore' });
let failed = 0;
try {
  for (let i = 0; i < 50; i++) {
    if (await fetch(base).then((r) => r.ok, () => false)) break;
    await new Promise((r) => setTimeout(r, 200));
  }
  for (const [path, persona, text] of routes) {
    const { stdout } = await run(chromium, ['--headless', '--disable-gpu', '--virtual-time-budget=4000', '--dump-dom', `${base}${path}?as=${persona}`], { maxBuffer: 1 << 24, timeout: 60000 });
    const ok = stdout.includes(text);
    if (!ok) failed++;
    console.log(`${ok ? 'ok  ' : 'FAIL'} ${path} as ${persona}`);
  }
} finally {
  server.kill();
}
console.log(`${routes.length - failed}/${routes.length} passed`);
process.exitCode = failed ? 1 : 0;
