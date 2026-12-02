// An older release of the addon, for mixed-version net tests (new Net(names, { dirs: { Name: oldRelease() } })).
// Extracted from git into the system temp folder once per revision. The game runs Lua 5.1, which prints a whole float
// as "123"; these tests run Lua 5.3, which prints "123.0", so an old hello summary ("t:n:sum") would be unreadable
// here and every type would look different. The old summary lines are rewritten with %d, which is what the game
// prints; nothing else of the old code changes.
import { execFileSync } from 'node:child_process';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
export const RELEASE_0_11_0 = '31256ab';
export function oldRelease(rev = RELEASE_0_11_0) {
  const dir = path.join(os.tmpdir(), `levelmates-${rev}`);
  const addon = path.join(dir, 'LevelMates');
  if (fs.existsSync(path.join(addon, '.ready'))) return addon;
  fs.rmSync(dir, { recursive: true, force: true });
  fs.mkdirSync(dir, { recursive: true });
  const tar = execFileSync('git', ['-C', path.join(here, '..'), 'archive', rev, 'LevelMates'], { maxBuffer: 64 << 20 });
  execFileSync('tar', ['-x', '-C', dir], { input: tar });
  const sync = path.join(addon, 'Sync.lua');
  let src = fs.readFileSync(sync, 'utf8');
  src = src.replace('local digest = t .. ":" .. n .. ":" .. sum', 'local digest = t .. ":" .. string.format("%d:%d", n, sum)');
  src = src.replace('theirs[t] ~= n .. ":" .. sum', 'theirs[t] ~= string.format("%d:%d", n, sum)');
  if (src.split('string.format("%d:%d", n, sum)').length - 1 !== 2) throw new Error('old release: summary lines not found in ' + sync);
  fs.writeFileSync(sync, src);
  fs.writeFileSync(path.join(addon, '.ready'), rev);
  return addon;
}
