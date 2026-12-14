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
  ['/runs/run-t3/forum', 'learner', 'Report this post'],
  ['/runs/run-t3/forum', 'learner', 'Raise a grievance'],
  ['/signin', 'visitor', 'OIDC provider'],
  ['/onboarding', 'newuser', 'Privacy notice'],
  ['/me', 'learner', 'T3: self-paced'],
  ['/me', 'visitor', '401 unauthenticated'],
  ['/me/enrolments/enr-1', 'learner', 'Certificate'],
  ['/me/profile', 'learner', 'Accessibility'],
  ['/me/privacy', 'learner', 'Delete my account'],
  ['/me/notices', 'learner', 'Mark as read'],
  ['/staff/runs', 'author', 'New run of'],
  ['/staff/runs', 'visitor', '403 forbidden'],
  ['/staff/runs/run-t5', 'moderator', 'take down'],
  ['/staff/runs/run-t2/revisions', 'author', 'Upload a ZIP'],
  ['/staff/courses', 'org_admin', 'Create course'],
  ['/staff/question-banks', 'author', 'New version'],
  ['/staff/roles', 'org_admin', 'Grant a role'],
  ['/staff/roles', 'author', 'Farid Khan'],
  ['/staff/reports', 'forum_moderator', 'Hide post'],
  ['/admin/users', 'platform_admin', 'Correct locked identity'],
  ['/admin/audit', 'log_auditor', '<td>org_admin</td>'],
  ['/admin/audit', 'privacy_officer', 'Joseph Mathew'],
  ['/admin/settings', 'platform_admin', 'email_pattern'],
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
