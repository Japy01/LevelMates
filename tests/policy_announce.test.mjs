// tests/policy_announce.test.mjs: the raid's loot announcements (0.12.1) are a chat send without a click, allowed by
// tests/policy.test.mjs as narrowly as the !info and !suplente whispers: in LootAnnounce.lua only, right under the line
// "policy: loot announce (officer setting)", never a whisper, in a file that hears no whispers; the marker anywhere
// else fails. Each case breaks one of those and must fail; the addon itself with the marker taken out fails.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const fail = (what, got) => { console.error(what, got); process.exit(1); };
const policy = path.resolve('tests/policy.test.mjs');
const run = (dir) => spawnSync('node', [policy, dir], { encoding: 'utf8' });
const fixture = (files) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-announce-'));
  for (const [name, text] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), text);
  return dir;
};
const mark = '\t-- policy: loot announce (officer setting): the leader\'s own lines\n';
const send = '\tlocal sent = ns.SendChat(w.text, kind)\n';
const whisper = '\tlocal sent = ns.SendChat(w.text, "WHISPER", nil, name)\n';
const hears = 'ev:RegisterEvent("CHAT_MSG_WHISPER")\n';
const cases = [
  ['the marked line in LootAnnounce.lua', { 'LootAnnounce.lua': mark + send }, 0],
  ['the line without its marker', { 'LootAnnounce.lua': send }, 1],
  ['a marked whisper', { 'LootAnnounce.lua': mark + whisper }, 1],
  ['LootAnnounce.lua hearing whispers', { 'LootAnnounce.lua': hears + mark + send }, 1],
  ['the marker in another file', { 'Loot.lua': mark + send }, 1],
];
const dirs = [];
try {
  for (const [what, files, status] of cases) {
    const dir = fixture(files);
    dirs.push(dir);
    const r = run(dir);
    if (r.status !== status) fail(`${what}: expected exit ${status}, got ${r.status}`, r.stdout + r.stderr);
  }
  const real = run('LevelMates');
  if (real.status !== 0) fail('the addon itself fails the policy', real.stdout + real.stderr);
  const copy = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-announce-addon-'));
  dirs.push(copy);
  fs.cpSync('LevelMates', copy, { recursive: true });
  const file = path.join(copy, 'LootAnnounce.lua');
  const text = fs.readFileSync(file, 'utf8');
  const stripped = text.split('\n').filter(l => !/policy: loot announce \(officer setting\)/.test(l)).join('\n');
  if (stripped === text) fail('LootAnnounce.lua has no marker', '');
  fs.writeFileSync(file, stripped);
  const broken = run(copy);
  if (broken.status !== 1) fail('the addon without the loot announce marker still passes', broken.stdout + broken.stderr);
} finally {
  for (const d of dirs) fs.rmSync(d, { recursive: true, force: true });
}
console.log('ok tests/policy_announce.test.mjs');
