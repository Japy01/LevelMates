// tests/sync_catchup_slices.net.mjs: one catch-up never overflows the send queue by itself. Two guildmates hold 900
// loot-ledger entries (a catch-up hands over up to 5000) and a guildmate logs in with none. The whole answer used to
// be queued at once into a queue of 300: ~600 dropped (other things with them), the newcomer never caught up, and
// every hello did it again. A catch-up now goes in slices that fit the room left in the queue, as it drains (900
// whispers take ~15 minutes). Meanwhile:
//  - a run (an urgent type) is not kept waiting behind it: the newcomer sees it at once;
//  - the other holder does not start the same catch-up a second time: not when the newcomer looks for a better copy
//    while the first one is still coming, nor on the newcomer's next hello (the one handing it over claims again).
import { Net, BULK } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, BULK + `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 }, Cris = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }
STUB.guildMembers.Dora = true
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local lk, qd = S.Store("lk"), S.Store("qd"); local now = GetServerTime()
if "${n}" ~= "Ben" then
  for i = 1, 900 do local id = string.format("lk%06d", i)
    lk[id] = { t = "lk", id = id, o = "Ana", v = now - 100000 + i, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end
  qd["c0ffee01"] = { t = "qd", id = "c0ffee01", o = "Dora", v = now - 3600, e = now + 86400, d = { d = 5, at = math.floor(now / 60) + 600 } }
end`);
net.advance(5);
const st = n => JSON.parse(net.run(n, `local _, ns = ...; local c = 0; for _ in pairs(ns.Sync.Store("lk")) do c = c + 1 end
  local w = 0; for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and ns.Comm.Decode(s.msg) == "lk" then w = w + 1 end end
  return string.format('{"lk":%d,"q":%d,"drop":%d,"whispered":%d,"qd":%d}', c, ns.Comm.stats.queued, ns.Comm.stats.dropped, w, ns.Sync.Get("qd", "c0ffee01") and 1 or 0)`));
let peak = 0, sawRun = null;
net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');
for (let s = 0; s < 1100; s += 10) {
  net.advance(10);
  peak = Math.max(peak, st('Ana').q, st('Cris').q);
  if (sawRun === null && st('Ben').qd === 1) sawRun = s + 10;
  if (s === 600) net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');   // the next hello, while the catch-up still goes on
}
const a = st('Ana'), b = st('Ben'), c = st('Cris');
const whispered = a.whispered + c.whispered;
console.log(`after 1100 s: Ben holds ${b.lk} of 900 and saw the run after ${sawRun} s; ${whispered} ledger whispers (Ana ${a.whispered}, Cris ${c.whispered}); dropped ${a.drop + c.drop}; queues peaked at ${peak}`);
let bad = 0;
if (b.lk !== 900) { console.error('FAIL: the newcomer did not catch up'); bad++; }
if (a.drop + c.drop > 0) { console.error('FAIL: the catch-up overflowed the queue'); bad++; }
if (peak > 40) { console.error('FAIL: the catch-up filled the queue'); bad++; }
if (sawRun === null || sawRun > 30) { console.error('FAIL: the run waited behind the ledger'); bad++; }
if (whispered > 950) { console.error('FAIL: the same catch-up was started twice'); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_catchup_slices.net.mjs');
