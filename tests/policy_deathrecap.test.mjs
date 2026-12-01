// tests/policy_deathrecap.test.mjs: the death recap rule of tests/policy.test.mjs holds. WarDeath.lua alone may name
// it; any other file (also in a subfolder, also as DeathRecap_GetEvents or DeathRecapFrame) fails the policy.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const fail = (what, got) => { console.error(what, got); process.exit(1); };
const policy = path.resolve('tests/policy.test.mjs');
const run = (dir) => spawnSync('node', [policy, dir], { encoding: 'utf8' });
const fixture = (files) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-'));
  for (const [name, text] of Object.entries(files)) {
    fs.mkdirSync(path.dirname(path.join(dir, name)), { recursive: true });
    fs.writeFileSync(path.join(dir, name), text);
  }
  return dir;
};
const ok = 'local ids = C_DeathRecap.GetRecapIDs()\n';
const cases = [
  ['WarDeath.lua alone', { 'WarDeath.lua': ok }, 0],
  ['a second file with C_DeathRecap', { 'WarDeath.lua': ok, 'Other.lua': 'local x = C_DeathRecap\n' }, 1],
  ['DeathRecap_GetEvents elsewhere', { 'WarDeath.lua': ok, 'Other.lua': 'local e = DeathRecap_GetEvents(1)\n' }, 1],
  ['DeathRecapFrame elsewhere', { 'WarDeath.lua': ok, 'Other.lua': 'DeathRecapFrame:Show()\n' }, 1],
  ['in a subfolder', { 'WarDeath.lua': ok, 'Locales/enUS.lua': 'L.X = "DeathRecap"\n' }, 1],
  ['a WarDeath.lua in a subfolder is not the allowed one', { 'Sub/WarDeath.lua': ok }, 1],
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
console.log('ok tests/policy_deathrecap.test.mjs');
