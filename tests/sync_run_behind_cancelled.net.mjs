// tests/sync_run_behind_cancelled.net.mjs: a run made days ahead and still to come reaches a late login, however many
// runs were cancelled since. A catch-up handed over the newest 20 records of a type, tombstones included, so 20
// cancellations newer than the run hid it from whoever logged in later (and every hello brought the same 20
// tombstones again, as the summaries still differed). Runs are now handed over whole (live, at most 20, and their
// tombstones).
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben']);
net.run('Ana', `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 } }
STUB.guildMembers.Cris = true
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local qd = S.Store("qd"); local now = GetServerTime()
-- Cris (offline) made a run for the weekend three days ago
qd["c0ffee01"] = { t = "qd", id = "c0ffee01", o = "Cris", v = now - 3 * 86400, e = now + 4 * 86400, d = { d = 5, at = math.floor(now / 60) + 2 * 1440 } }
-- since then, 20 runs were made and cancelled
for i = 1, 20 do local id = string.format("dead%04d", i)
  qd[id] = { t = "qd", id = id, o = "Ana", v = now - 86400 + i * 60, e = now + 6 * 86400, dead = true } end`);
net.run('Ben', `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 } }
STUB.guildMembers.Cris = true
ns.Roster.InvalidateGuildRoster()`);
net.advance(5);
net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');
net.advance(90);
const got = net.run('Ben', 'local _, ns = ...; return ns.Sync.Get("qd", "c0ffee01") and 1 or 0');
console.log(`Ben sees Cris's run: ${got}`);
if (got !== 1) { console.error('FAIL: a run still to come was hidden behind cancelled ones'); process.exit(1); }
const whispers = () => Number(net.run('Ana', `local _, ns = ...; local n = 0
  for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" then local k, f = ns.Comm.Decode(s.msg); if k == "qd" or (k == "x" and f.t == "qd") then n = n + 1 end end end; return n`));
const first = whispers();
for (let i = 0; i < 2; i++) { net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()'); net.advance(60); }
if (whispers() > first) { console.error(`FAIL: later hellos still cost ${whispers() - first} run whispers`); process.exit(1); }
console.log('ok tests/sync_run_behind_cancelled.net.mjs');
