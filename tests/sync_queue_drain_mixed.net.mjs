// tests/sync_queue_drain_mixed.net.mjs: the 0.11.0 report (a send queue pinned at 300, thousands dropped, a group
// not seen by a guildmate logging in late) during the rollout: seven guildmates, two still on 0.11.0 (Eva, Fede).
// All hold ~600 wall entries (each a different 90%), 55 builds, a loot ledger of 300 entries and four bounty claims
// made by two hunters. Dani, an officer, was away while the newest 60 ledger entries and the claims were made; she
// logs in two minutes after Santo makes a group. The server lets 0.3 messages a second through. Each re-says hello
// every 10-12 minutes.
// This version must: drop nothing, keep its queues short (a catch-up goes in slices), show Dani the group within two
// minutes (the ledger's catch-up is 300 whispers, ~17 minutes at that rate), get her the claims and the ledger, and
// once that is done whisper nothing to another new client. The 0.11.0 guildmates still send their old summaries for
// the wall and the officer-relayed types, and the new clients answer them (a batch every 10-12 minutes per old
// client), so the new queues are not empty all the time: they must empty between those answers (each new client's
// queue is empty at some point of the last 15 minutes). What the old clients cost is printed, not asserted. With
// every client on this version, tests/sync_queue_drain.net.mjs checks the queues stay empty.
import { Net, BULK } from '../tools/lua-net.mjs';
import { oldRelease } from '../tools/old-release.mjs';
const names = ['Santo', 'Ana', 'Ben', 'Cris', 'Dani', 'Eva', 'Fede'];
const OLD = ['Eva', 'Fede'], NEW = names.filter(n => !OLD.includes(n));
const MINUTES = 45, CREATE = 12, LATE = 'Dani', JOIN = CREATE + 2;
let seed = 4242; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
const mates = Array.from({ length: 50 }, (_, i) => 'Mate' + String.fromCharCode(65 + (i % 26)) + String.fromCharCode(97 + Math.floor(i / 26)));
const everyone = names.concat(mates);
const old = oldRelease();
const net = new Net(names, { dirs: Object.fromEntries(OLD.map(n => [n, old])) });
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
  const parts = [(OLD.includes(n) ? '' : BULK) + `local _, ns = ...
for _, m in ipairs({ ${mates.map(m => JSON.stringify(m)).join(',')} }) do STUB.guildMembers[m] = true end
STUB.memberInfo = {}
for _, m in ipairs({ ${names.map(m => JSON.stringify(m)).join(',')} }) do STUB.memberInfo[m] = { presence = 1 } end
STUB.guildRoles = { Santo = 1, Ana = 2, Dani = 2 }   -- Santo leads the guild; Ana and Dani are officers
ns.Roster.InvalidateGuildRoster()
math.randomseed(${ci + 7})
-- the server's throttle: 0.3 messages a second, a burst of 3
local real, budget, last = C_ChatInfo.SendAddonMessage, 0, 0
C_ChatInfo.SendAddonMessage = function(...)
  budget = math.min(3, budget + (GetTime() - last) * 0.3); last = GetTime()
  if budget < 1 then return 8 end
  budget = budget - 1; return real(...)
end
local S = ns.Sync; local fe, tb, lk, wc = S.Store("fe"), S.Store("tbr"), S.Store("lk"), S.Store("wc")
local now = GetServerTime()
-- the loot ledger (Ana keeps it): Dani was away for the newest 60
for i = 1, ${n === LATE ? 240 : 300} do local id = string.format("lk%06d", i)
  lk[id] = { t = "lk", id = id, o = "Ana", v = now - 100000 + i * 60, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end
-- bounty claims Ben and Cris made while Dani was away (the others heard them live)
if "${n}" ~= "${LATE}" then
  for i, h in ipairs({ "Ben", "Ben", "Cris", "Cris" }) do
    local id = "b0b0b0b0." .. ns.NameKey(h) .. "." .. string.format("%x", 1000 + i)
    wc[id] = { t = "wc", id = id, o = h, v = now - 3000 + i, e = now + 86400 * 20, d = { b = "b0b0b0b0", n = "Enemy", z = "Zone", at = now - 3000 } }
  end
end`];
  for (const r of pool) {
    if (rnd() < 0.10 && r.o !== n) continue;
    parts.push(`fe["${r.id}"] = { t = "fe", id = "${r.id}", o = "${r.o}", v = ${r.v}, e = ${(r.t + 7 * 1440) * 60}, d = { k = "lvl", a = ${r.a}, t = ${r.t} } }`);
  }
  for (let i = 0; i < 55; i++) parts.push(`do local id = S.OwnerRecordId("${everyone[i]}"); tb[id] = { t = "tbr", id = id, o = "${everyone[i]}", v = ${T0 - 3600 * (i + 1)}, e = ${T0 + 20 * 86400}, d = { c = "WARRIOR", s = ${i}, l = 60, p = "1001:9" } } end`);
  net.run(n, parts.join('\n'));
});
const newSet = JSON.stringify(Object.fromEntries(NEW.map(n => [n, true]))).replace(/"(\w+)":/g, '$1 =').replace(/:/g, '=');
const stat = n => JSON.parse(net.run(n, `local _, ns = ...; local C, S = ns.Comm, ns.Sync
  local function live(t) local c = 0; for _, r in pairs(S.Store(t)) do if not r.dead then c = c + 1 end end; return c end
  local w, ww = 0, 0; local new = ${newSet}
  for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" then w = w + 1; if new[(s.target or ""):match("^[^%-]+")] then ww = ww + 1 end end end
  return string.format('{"q":%d,"drop":%d,"sent":%d,"whispers":%d,"toNew":%d,"qd":%d,"wc":%d,"lk":%d}',
    C.stats.queued, C.stats.dropped, #STUB.sent, w, ww, live("qd"), live("wc"), live("lk"))`));
net.leave(LATE);
let lateSaw = null, last, at15 = null, at6 = null, peak = 0;
const emptied = new Set();
for (let m = 1; m <= MINUTES; m++) {
  if (m === CREATE) net.run('Santo', 'local _, ns = ...; assert(ns.Meetups.Create(5, ns.Meetups.Now() + 600, "Upper", "T", false))');
  if (m === JOIN) { net.join(LATE); net.run(LATE, 'local _, ns = ...; ns.Roster.Announce()'); }
  if (net.gone.has(LATE)) net.run(LATE, 'STUB.Advance(60)');   // its clock goes on while it is away
  for (let s = 0; s < 60; s += 10) {
    net.advance(10);
    if (lateSaw === null && !net.gone.has(LATE) && stat(LATE).qd >= 1) lateSaw = (m - 1) * 60 + s + 10 - (JOIN - 1) * 60;
    for (const n of NEW) {
      if (net.gone.has(n)) continue;
      const q = stat(n).q;
      peak = Math.max(peak, q);
      if (m > MINUTES - 15 && q === 0) emptied.add(n);
    }
  }
  last = names.map(stat);
  if (m === MINUTES - 15) at15 = last;
  if (m === MINUTES - 6) at6 = last;
  if (m % 5 === 0) console.log(`min ${m}: ` + names.map((n, i) => `${n}${OLD.includes(n) ? '(old)' : ''} q=${last[i].q} drop=${last[i].drop}`).join(' | '));
}
const idx = n => names.indexOf(n);
const sum = (list, key, s = last) => list.reduce((a, n) => a + s[idx(n)][key], 0);
const perHour = list => Math.round((sum(list, 'sent') - sum(list, 'sent', at15)) * 4);
const toNew6 = sum(NEW, 'toNew') - sum(NEW, 'toNew', at6);
const pinned = NEW.filter(n => !emptied.has(n));
const dani = last[idx(LATE)];
console.log(`new: ${sum(NEW, 'drop')} dropped, ${perHour(NEW)} msgs/h over the last 15 min, longest queue ${peak}, never empty in the last 15 min: ${pinned.join(', ') || 'none'}, ${toNew6} catch-up whispers between new clients in the last 6 min`);
console.log(`old: ${sum(OLD, 'drop')} dropped, ${perHour(OLD)} msgs/h over the last 15 min`);
console.log(`${LATE}: saw the group ${lateSaw === null ? 'never' : 'after ' + lateSaw + ' s'}; holds ${dani.wc} of 4 claims and ${dani.lk} of 300 ledger entries`);
let bad = 0;
if (sum(NEW, 'drop') > 0) { console.error('FAIL: this version dropped messages'); bad++; }
if (pinned.length) { console.error('FAIL: a queue never drained: ' + pinned.join(', ')); bad++; }
if (peak > 40) { console.error('FAIL: a queue grew long: ' + peak); bad++; }
if (toNew6 > 20) { console.error('FAIL: hellos between new clients with nothing to repair still bring catch-up batches'); bad++; }
if (lateSaw === null || lateSaw > 120) { console.error(`FAIL: ${LATE} did not see the group within 2 minutes of logging in`); bad++; }
if (dani.wc !== 4) { console.error(`FAIL: ${LATE} did not get the claims made while she was away`); bad++; }
if (dani.lk !== 300) { console.error(`FAIL: ${LATE} did not catch up on the loot ledger`); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_queue_drain_mixed.net.mjs');
