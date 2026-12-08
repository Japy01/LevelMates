// tests/policy_bench.test.mjs: the bench's "!suplente" reply (spec 2026-12-08-levelmates-standby-design) is the second
// opt-in whisper tests/policy.test.mjs allows, as narrowly as !info's: a WHISPER right under the line
// "policy: !suplente opt-in reply", in Info.lua only; Standby.lua sends no chat at all; any other file that hears
// whispers sends none. Each case breaks one of those and must fail; the addon itself with the marker taken out fails.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const fail = (what, got) => { console.error(what, got); process.exit(1); };
const policy = path.resolve('tests/policy.test.mjs');
const run = (dir) => spawnSync('node', [policy, dir], { encoding: 'utf8' });
const fixture = (files) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-bench-'));
  for (const [name, text] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), text);
  return dir;
};
const infoMark = '\t-- policy: !info opt-in reply (an officer\'s own setting)\n\tsent = ns.SendChat(text, "WHISPER", nil, name)\n';
const benchMark = '\t-- policy: !suplente opt-in reply (an officer\'s own setting)\n\tsent = ns.SendChat(text, "WHISPER", nil, name)\n';
const benchBare = '\tsent = ns.SendChat(text, "WHISPER", nil, name)\n';
const benchGuild = '\t-- policy: !suplente opt-in reply\n\tsent = ns.SendChat(text, "GUILD")\n';
const hears = 'ev:RegisterEvent("CHAT_MSG_WHISPER")\n';
const cases = [
  ['both marked whispers in Info.lua', { 'Info.lua': hears + infoMark + benchMark }, 0],
  ['the bench reply without its marker', { 'Info.lua': hears + infoMark + benchBare }, 1],
  ['the bench reply to the guild', { 'Info.lua': hears + infoMark + benchGuild }, 1],
  ['Standby.lua sending chat, even marked', { 'Standby.lua': benchMark }, 1],
  ['the marker in another file that hears whispers', { 'Bench.lua': hears + benchMark }, 1],
];
const dirs = [];
try {
  for (const [what, files, status] of cases) {
    const dir = fixture(files);
    dirs.push(dir);
    const r = run(dir);
    if (r.status !== status) fail(`${what}: expected exit ${status}, got ${r.status}`, r.stdout + r.stderr);
  }
  // the addon as it is passes; with the !suplente marker taken out of Info.lua, it fails
  const real = run('LevelMates');
  if (real.status !== 0) fail('the addon itself fails the policy', real.stdout + real.stderr);
  const copy = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-bench-addon-'));
  dirs.push(copy);
  fs.cpSync('LevelMates', copy, { recursive: true });
  const info = path.join(copy, 'Info.lua');
  const text = fs.readFileSync(info, 'utf8');
  const stripped = text.split('\n').filter(l => !/policy: !suplente opt-in reply/.test(l)).join('\n');
  if (stripped === text) fail('Info.lua has no !suplente marker', '');
  fs.writeFileSync(info, stripped);
  const broken = run(copy);
  if (broken.status !== 1) fail('the addon without the !suplente marker still passes', broken.stdout + broken.stderr);
} finally {
  for (const d of dirs) fs.rmSync(d, { recursive: true, force: true });
}
console.log('ok tests/policy_bench.test.mjs');
