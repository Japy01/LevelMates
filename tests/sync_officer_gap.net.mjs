// tests/sync_officer_gap.net.mjs: an officer who misses a member's own build gets it from that member, and then the
// hellos stop costing whispers. Members hold 56 builds (55 guildmates' and Cris's own), the officer 55 (not Cris's).
// Members cannot relay others' builds; Cris used to refuse to answer at all, so the officer never got his build and
// re-whispered all 55 on every member hello, forever.
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const T0 = 1760000000;
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 }, Cris = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }
for i = 1, 60 do STUB.guildMembers["Mate" .. i] = true end
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local tb = S.Store("tbr")
for i = 1, 55 do local o = "Mate" .. i; local id = S.OwnerRecordId(o)
  tb[id] = { t = "tbr", id = id, o = o, v = ${T0} - 3600 * i, e = ${T0} + 20 * 86400, d = { c = "WARRIOR", s = i, l = 60, p = "1001:9" } } end
if "${n}" ~= "Ana" then local id = S.OwnerRecordId("Cris")
  tb[id] = { t = "tbr", id = id, o = "Cris", v = ${T0} - 100, e = ${T0} + 20 * 86400, d = { c = "MAGE", s = 1, l = 60, p = "1001:9" } } end`);
net.advance(5);
// builds whispered by everyone so far (read from what really went, the same on every version)
const whispered = () => ['Ana', 'Ben', 'Cris'].reduce((sum, who) => sum + Number(net.run(who, `local _, ns = ...; local n = 0
  for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and ns.Comm.Decode(s.msg) == "tbr" then n = n + 1 end end; return n`)), 0);
const has = () => net.run('Ana', 'local _, ns = ...; return ns.Sync.Store("tbr")[ns.Sync.OwnerRecordId("Cris")] and 1 or 0');
const round = () => {
  for (const n of ['Ben', 'Cris']) { net.run(n, 'local _, ns = ...; ns.Sync.Hello()'); net.advance(120); }
  net.run('Ana', 'local _, ns = ...; ns.Sync.Hello()'); net.advance(120);
};
round();
const first = whispered();
console.log(`round 1: ${first} builds whispered; Ana has Cris's build: ${has()}`);
if (has() !== 1) { console.error("FAIL: the officer never got the member's own build"); process.exit(1); }
for (let i = 0; i < 3; i++) round();
const later = whispered() - first;
console.log(`rounds 2-4: ${later} builds whispered`);
if (later > 0) { console.error('FAIL: everyone holds the same builds, yet hellos still cost whispers'); process.exit(1); }
console.log('ok tests/sync_officer_gap.net.mjs');
