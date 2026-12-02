// tests/sync_catchup_slices.net.mjs: one catch-up never overflows the send queue by itself. An officer holds 900
// loot-ledger entries (a catch-up hands over up to 5000) and a guildmate logs in with none. The whole answer used to
// be queued at once into a queue of 300: ~600 dropped (other things with them), the newcomer never caught up, and
// every hello did it again. A catch-up now goes in slices that fit the room left in the queue, as it drains.
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben']);
for (const n of ['Ana', 'Ben']) net.run(n, `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local lk = S.Store("lk"); local now = GetServerTime()
if "${n}" == "Ana" then for i = 1, 900 do local id = string.format("lk%06d", i)
  lk[id] = { t = "lk", id = id, o = "Ana", v = now - 100000 + i, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end end`);
net.advance(5);
const st = n => JSON.parse(net.run(n, `local _, ns = ...; local c = 0; for _ in pairs(ns.Sync.Store("lk")) do c = c + 1 end
  return string.format('{"lk":%d,"q":%d,"drop":%d}', c, ns.Comm.stats.queued, ns.Comm.stats.dropped)`));
let peak = 0;
net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');
for (let s = 0; s < 1000; s += 10) { net.advance(10); peak = Math.max(peak, st('Ana').q); }
const a = st('Ana'), b = st('Ben');
console.log(`after 1000 s: Ben holds ${b.lk} of 900; Ana dropped ${a.drop}, her queue peaked at ${peak} and holds ${a.q}`);
let bad = 0;
if (b.lk !== 900) { console.error('FAIL: the newcomer did not catch up'); bad++; }
if (a.drop > 0) { console.error('FAIL: the catch-up overflowed the queue'); bad++; }
if (peak > 100) { console.error('FAIL: the catch-up filled the queue'); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_catchup_slices.net.mjs');
