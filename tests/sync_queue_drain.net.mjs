// tests/sync_queue_drain.net.mjs: the 0.11.0 report — a send queue pinned at its 300 cap, thousands dropped, and
// guildmates not seeing a group its creator had made. Five guildmates (two officers) hold ~600 wall entries (each a
// different 90%) and 55 builds; the server lets 0.3 messages a second through (the hidden channel is throttled harder
// than the addon's own 1/s). Each re-says hello every 10-12 minutes. Before the fix the hellos' summaries never
// matched (the wall hands over 40 of hundreds; officers relay builds, members do not), so every hello brought whole
// catch-up batches, the officers' queues filled and dropped. Now nothing is dropped, once the catch-ups are done the
// queues drain and later hellos cost nothing, and a guildmate logging in late sees the group.
import { Net } from '../tools/lua-net.mjs';
const names = ['Santo', 'Ana', 'Ben', 'Cris', 'Dani'];
const MINUTES = 28, CREATE = 12, LATE = 'Dani';
let seed = 4242; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
const mates = Array.from({ length: 50 }, (_, i) => 'Mate' + String.fromCharCode(65 + (i % 26)) + String.fromCharCode(97 + Math.floor(i / 26)));
const everyone = names.concat(mates);
const net = new Net(names);
const T0 = 1760000000, nowMin = Math.floor(T0 / 60);
const pool = [], seen = new Set();
while (pool.length < 600) {
  const o = everyone[Math.floor(rnd() * everyone.length)];
  const t = nowMin - Math.floor(rnd() * 7 * 1440);
  const a = 1 + Math.floor(rnd() * 59);
  const id = o.slice(0, 8) + t.toString(16) + 'lvl' + a.toString(16);
  if (seen.has(id)) continue; seen.add(id);
  pool.push({ id, o, t, a, v: t * 60 + Math.floor(rnd() * 59) });
}
names.forEach((n, ci) => {
  const parts = [`local _, ns = ...
for _, m in ipairs({ ${mates.map(m => JSON.stringify(m)).join(',')} }) do STUB.guildMembers[m] = true end
STUB.memberInfo = {}
for _, m in ipairs({ ${names.map(m => JSON.stringify(m)).join(',')} }) do STUB.memberInfo[m] = { presence = 1 } end
STUB.guildRoles = { Santo = 2, Ana = 1 }
ns.Roster.InvalidateGuildRoster()
math.randomseed(${ci + 7})
-- the server's throttle: 0.3 messages a second, a burst of 3
local real, budget, last = C_ChatInfo.SendAddonMessage, 0, 0
C_ChatInfo.SendAddonMessage = function(...)
  budget = math.min(3, budget + (GetTime() - last) * 0.3); last = GetTime()
  if budget < 1 then return 8 end
  budget = budget - 1; return real(...)
end
local S = ns.Sync; local fe, tb = S.Store("fe"), S.Store("tbr")`];
  for (const r of pool) {
    if (rnd() < 0.10 && r.o !== n) continue;
    parts.push(`fe["${r.id}"] = { t = "fe", id = "${r.id}", o = "${r.o}", v = ${r.v}, e = ${(r.t + 7 * 1440) * 60}, d = { k = "lvl", a = ${r.a}, t = ${r.t} } }`);
  }
  for (let i = 0; i < 55; i++) parts.push(`do local id = S.OwnerRecordId("${everyone[i]}"); tb[id] = { t = "tbr", id = id, o = "${everyone[i]}", v = ${T0 - 3600 * (i + 1)}, e = ${T0 + 20 * 86400}, d = { c = "WARRIOR", s = ${i}, l = 60, p = "1001:9" } } end`);
  net.run(n, parts.join('\n'));
});
const stat = n => JSON.parse(net.run(n, `local _, ns = ...; local C = ns.Comm; local w = 0
  for k, v in pairs(C.sentKinds) do if k:sub(1, 1) == ">" then w = w + v end end
  local qd = 0; for _, r in pairs(ns.Sync.Store("qd")) do if not r.dead then qd = 1 end end
  return string.format('{"q":%d,"drop":%d,"sent":%d,"whispers":%d,"qd":%d}', C.stats.queued, C.stats.dropped, C.stats.sent, w, qd)`));
net.leave(LATE);
let lateSaw = null, dropsLate = 0, whispersAt = 0, last;
for (let m = 1; m <= MINUTES; m++) {
  if (m === CREATE) net.run('Santo', 'local _, ns = ...; assert(ns.Meetups.Create(5, ns.Meetups.Now() + 600, "Upper", "T", false))');
  if (m === CREATE + 2) { net.join(LATE); net.run(LATE, 'local _, ns = ...; ns.Roster.Announce()'); }
  if (net.gone.has(LATE)) net.run(LATE, 'STUB.Advance(60)');   // its clock goes on while it is away
  net.advance(60);
  const s = names.map(stat);
  if (m === MINUTES - 6) whispersAt = s.reduce((a, x) => a + x.whispers, 0);
  dropsLate = s.reduce((a, x) => a + x.drop, 0);
  last = s;
  if (lateSaw === null && !net.gone.has(LATE) && stat(LATE).qd === 1) lateSaw = m - (CREATE + 2);
  if (m % 4 === 0) console.log(`min ${m}: ` + names.map((n, i) => `${n} q=${s[i].q} drop=${s[i].drop} sent=${s[i].sent}`).join(' | '));
}
const whispersAfter = last.reduce((a, x) => a + x.whispers, 0) - whispersAt, longest = Math.max(...last.map(x => x.q));
console.log(`drops ${dropsLate}; at the end the longest queue is ${longest} and the last 6 minutes cost ${whispersAfter} catch-up whispers; ${LATE} saw the group ${lateSaw === null ? 'never' : 'after ' + lateSaw + ' min'}`);
let bad = 0;
if (dropsLate > 0) { console.error('FAIL: messages dropped'); bad++; }
if (longest >= 10) { console.error('FAIL: a queue did not drain'); bad++; }
if (whispersAfter > 20) { console.error('FAIL: hellos with nothing to repair still bring catch-up batches'); bad++; }
if (lateSaw === null || lateSaw > 3) { console.error(`FAIL: ${LATE} did not see the group within 3 minutes of logging in`); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_queue_drain.net.mjs');
