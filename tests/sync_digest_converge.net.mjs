// tests/sync_digest_converge.net.mjs: a hello's summary must be able to match. Two guildmates who hold the same
// thing must not answer each other's hellos with catch-up batches forever:
//  - builds (tbr) are relayed by officers only; a summary that counted only what I may relay made an officer (55)
//    and a member (1, their own) differ on every hello, and the officer whispered all 55 again (and again on retry);
//  - the wall (fe) hands over its 40 newest, but the summary covered every record of the last two days: two
//    players with the same 40 newest and a different older one differed forever, and got the same 40 again.
// A real gap is still repaired, once.
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben']);
const T0 = 1760000000, nowMin = Math.floor(T0 / 60);
const fail = msg => { console.error('FAIL', msg); process.exit(1); };
const setup = (skipOld, skipNew) => `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }   -- Ana leads the guild: she relays builds; Ben does not
for i = 1, 60 do STUB.guildMembers["Mate" .. i] = true end
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync
local tb, fe = S.Store("tbr"), S.Store("fe")
for i = 1, 55 do
  local o = "Mate" .. i
  local id = S.OwnerRecordId(o)
  tb[id] = { t = "tbr", id = id, o = o, v = ${T0} - 3600 * i, e = ${T0} + 20 * 86400, d = { c = "WARRIOR", s = i, l = 60, p = "1001:9" } }
end
-- 120 wall entries in the last day: the 40 newest are i = 81..120
for i = 1, 120 do
  if not (${skipOld} and i == 10) and not (${skipNew} and i == 100) then
    local t = ${nowMin} - 1440 + i * 10
    local id = "Mate" .. (i % 60 + 1) .. string.format("%x", t) .. "lvl1"
    fe[id] = { t = "fe", id = id, o = "Mate" .. (i % 60 + 1), v = t * 60, e = (t + 7 * 1440) * 60, d = { k = "lvl", a = 1, t = t } }
  end
end`;
net.run('Ana', setup(false, false));
net.run('Ben', setup(true, true));   // Ben lacks an old entry (outside the 40 newest) and a new one (inside)
net.advance(5);
const count = (who, kind) => net.run(who, `local _, ns = ...; return ns.Comm.sentKinds[">${kind}"] or 0`);
const has = (who, i) => net.run(who, `local _, ns = ...; local t = ${nowMin} - 1440 + ${i} * 10; return ns.Sync.Store("fe")["Mate${i % 60 + 1}" .. string.format("%x", t) .. "lvl1"] and 1 or 0`);
// Ben's first hello: Ana fills the real gap (the new entry)
net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');
net.advance(90);   // the answer is 40 whispers at one a second
if (has('Ben', 100) !== 1) fail('Ben did not get the missing new wall entry');
const fe1 = count('Ana', 'fe'), tb1 = count('Ana', 'tbr');
console.log(`after the first hello: Ana whispered ${fe1} wall entries and ${tb1} builds`);
// Ben's next hellos: nothing is missing that a catch-up would hand over, so nothing should be whispered
for (let i = 0; i < 3; i++) { net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()'); net.advance(40); }
const fe2 = count('Ana', 'fe') - fe1, tb2 = count('Ana', 'tbr') - tb1;
console.log(`three more hellos: Ana whispered ${fe2} wall entries and ${tb2} builds`);
if (tb1 > 0) fail(`Ana and Ben hold the same 55 builds, yet Ana whispered ${tb1}`);
if (fe2 > 0 || tb2 > 0) fail(`hellos with nothing to repair still cost ${fe2} wall entries and ${tb2} builds`);
console.log('ok tests/sync_digest_converge.net.mjs');
