// tests/sync_digest_mixed.net.mjs: guildmates on 0.11.0 and on this version, holding the same records, must not
// answer each other's hellos more than two 0.11.0 guildmates did. A hello's summary changed only for the types whose
// old summary could never match (the wall; types only officers relay); a type like guild firsts (30 records, more
// than a catch-up's default 20) keeps the old summary, so old and new still match on it. Builds: an officer still on
// 0.11.0 and a member on this version holding the same builds now match too (the old member's summary counted only
// their own build, and the officer re-whispered all of them on every hello).
import { Net } from '../tools/lua-net.mjs';
import { oldRelease } from '../tools/old-release.mjs';
const old = oldRelease();
const T0 = 1760000000;
const setup = `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }   -- Ana leads the guild: she relays builds; Ben does not
for i = 1, 60 do STUB.guildMembers["Mate" .. i] = true end
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local g, tb = S.Store("gfi"), S.Store("tbr"); local now = GetServerTime()
for i = 1, 30 do local id = "lvl" .. i; g[id] = { t = "gfi", id = id, o = (i % 2 == 0) and "Ana" or "Ben", v = now - 1000 * i, e = now + 86400 * 100, d = { w = "x", a = 1700000000 } } end
for i = 1, 55 do local o = "Mate" .. i; local id = S.OwnerRecordId(o)
  tb[id] = { t = "tbr", id = id, o = o, v = ${T0} - 3600 * i, e = ${T0} + 20 * 86400, d = { c = "WARRIOR", s = i, l = 60, p = "1001:9" } } end`;
// What three rounds of hellos cost, by kind, when Ana and/or Ben run 0.11.0.
function rounds(oldOnes) {
  const dirs = {}; for (const n of oldOnes) dirs[n] = old;
  const net = new Net(['Ana', 'Ben'], { dirs });
  for (const n of ['Ana', 'Ben']) net.run(n, setup);
  net.advance(5);
  const count = () => ['Ana', 'Ben'].reduce((acc, who) => {
    const out = net.run(who, `local _, ns = ...; local g, b, all = 0, 0, 0
      for _, s in ipairs(STUB.sent) do all = all + 1; if s.chatType == "WHISPER" then local k = ns.Comm.Decode(s.msg); if k == "gfi" then g = g + 1 elseif k == "tbr" then b = b + 1 end end end
      return g .. " " .. b .. " " .. all`).split(' ').map(Number);
    return [acc[0] + out[0], acc[1] + out[1], acc[2] + out[2]];
  }, [0, 0, 0]);
  const before = count();
  for (let i = 0; i < 3; i++) {
    net.run('Ana', 'local _, ns = ...; ns.Sync.Hello()'); net.advance(60);
    net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()'); net.advance(60);
  }
  const after = count();
  return { gfi: after[0] - before[0], tbr: after[1] - before[1], all: after[2] - before[2] };
}
const oo = rounds(['Ana', 'Ben']), on = rounds(['Ana']), no = rounds(['Ben']), nn = rounds([]);
const show = (s, r) => console.log(`${s}: ${r.gfi} guild firsts and ${r.tbr} builds whispered, ${r.all} messages in all`);
show('both on 0.11.0      ', oo); show('officer old, member new', on); show('officer new, member old', no); show('both new            ', nn);
let bad = 0;
for (const [name, r] of [['officer old, member new', on], ['officer new, member old', no]]) {
  if (r.gfi > oo.gfi) { console.error(`FAIL: ${name}: guild firsts cost ${r.gfi} whispers, two 0.11.0 guildmates ${oo.gfi}`); bad++; }
  // builds between a new officer and an old member: the old member's summary still counts only their own build, so
  // this is the 0.11.0 loop (the rollout cost), give or take the timing of a retry
  if (r.tbr > oo.tbr * 1.1) { console.error(`FAIL: ${name}: builds cost ${r.tbr} whispers, two 0.11.0 guildmates ${oo.tbr}`); bad++; }
}
if (on.tbr > 0) { console.error(`FAIL: an old officer and a new member hold the same builds, yet ${on.tbr} were whispered`); bad++; }
if (nn.gfi + nn.tbr > 0) { console.error('FAIL: two new guildmates holding the same still whisper'); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_digest_mixed.net.mjs');
