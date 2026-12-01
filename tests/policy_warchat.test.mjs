// tests/policy_warchat.test.mjs: in the war list's files (War*.lua, Bounty*.lua, WantedPoster.lua) ns.SendChat is
// click-only, as SendChatMessage is everywhere: a bounty's guild chat and Discord lines go out only from a click
// (tests/policy.test.mjs; spec 2026-12-01-levelmates-war-list-design, phase 2). Other files keep their own rules.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const fail = (what, got) => { console.error(what, got); process.exit(1); };
const policy = path.resolve('tests/policy.test.mjs');
const run = (dir) => spawnSync('node', [policy, dir], { encoding: 'utf8' });
const fixture = (files) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-'));
  for (const [name, text] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), text);
  return dir;
};
const timer = 'C_Timer.After(1, function() ns.SendChat("x", "GUILD") end)\n';
const click = 'b:SetScript("OnClick", function() ns.SendChat("x", "GUILD") end)\n';
const marked = '-- policy: click paths only (the poster\'s buttons)\nfunction WP.Say(line)\n\treturn ns.SendChat(line, "GUILD")\nend\n';
const cases = [
  ['Bounty.lua from a timer', { 'Bounty.lua': timer }, 1],
  ['WantedPoster.lua from a timer', { 'WantedPoster.lua': timer }, 1],
  ['BountyView.lua from a timer', { 'BountyView.lua': timer }, 1],
  ['WarWatch.lua from a timer', { 'WarWatch.lua': timer }, 1],
  ['a click handler', { 'WantedPoster.lua': click }, 0],
  ['a function marked as click paths only', { 'WantedPoster.lua': marked }, 0],
  ['another file keeps its own rules', { 'GuildNotice.lua': timer }, 0],
];
const dirs = [];
try {
  for (const [what, files, status] of cases) {
    const dir = fixture(files);
    dirs.push(dir);
    const r = run(dir);
    if (r.status !== status) fail(`${what}: expected exit ${status}, got ${r.status}`, r.stdout + r.stderr);
  }
} finally {
  for (const d of dirs) fs.rmSync(d, { recursive: true, force: true });
}
console.log('ok tests/policy_warchat.test.mjs');
