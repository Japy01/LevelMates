// tests/sync_catchup_round_robin.net.mjs: a long catch-up does not hold the others back. Ana (an officer) holds 900
// loot-ledger entries and five war guilds; Dan and Ben log in with nothing, then Cris (who has the ledger but not the
// war guilds). The catch-ups went one after the other: Ben's war guilds and Cris's waited behind Dan's ledger (900 whispers,
// a quarter of an hour), and a waiting catch-up counted its time in line as "no progress", so after 10 minutes it was
// dropped unsent (and meanwhile Ana reclaimed Cris's hellos for it, so nobody else answered). Now the catch-ups of the
// normal types take turns, one record each, as the queue drains (urgent ones still first, in order), and a catch-up
// goes stale only when nothing at all could go out for 10 minutes. Ben still gets the whole ledger.
import { Net, BULK } from '../tools/lua-net.mjs';
const names = ['Ana', 'Ben', 'Cris', 'Dan'];
const net = new Net(names);
names.forEach((n, ci) => net.run(n, BULK + `local _, ns = ...
math.randomseed(${ci} + 11)
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 }, Cris = { presence = 1 }, Dan = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }
for i = 1, 5 do STUB.guildMembers["Mate" .. i] = true end
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local lk, g = S.Store("lk"), S.Store("wg"); local now = GetServerTime()
if "${n}" == "Ana" or "${n}" == "Cris" then
  for i = 1, 900 do local id = string.format("lk%06d", i)
    lk[id] = { t = "lk", id = id, o = "Ana", v = now - 100000 + i, e = now + 86400 * 100, d = { w = "Ben", p = 10, k = "att", r = "raid" } } end
end
if "${n}" == "Ana" then
  for i = 1, 5 do local n = "Enemy" .. i; local id = ns.NameKey(n); g[id] = { t = "wg", id = id, o = "Ana", v = now - 1000 * i, e = now + 86400 * 100, d = { n = n } } end
end`));
net.advance(5);
const count = (n, t) => Number(net.run(n, `local _, ns = ...; local c = 0; for _ in pairs(ns.Sync.Store("${t}")) do c = c + 1 end; return c`));
net.run('Ben', 'local _, ns = ...; ns.Sync.Hello()');
net.advance(30);
net.run('Cris', 'local _, ns = ...; ns.Sync.Hello()');
let ben = null, cris = null, ledger = null;
for (let s = 30; s < 2000 && ledger === null; s += 10) {   // Ana may be handing Dan the same ledger: they take turns
  net.advance(10);
  if (ben === null && count('Ben', 'wg') === 5) ben = s + 10;
  if (cris === null && count('Cris', 'wg') === 5) cris = s + 10;
  if (count('Ben', 'lk') === 900) ledger = s + 10;
}
console.log(`Ben got the war guilds at t=${ben}, Cris at t=${cris} (his hello at t=30); Ben's ledger complete at t=${ledger}`);
let bad = 0;
if (ben === null || ben > 120) { console.error('FAIL: Ben\'s war guilds waited behind a ledger'); bad++; }
if (cris === null || cris > 150) { console.error('FAIL: Cris\'s war guilds waited behind a ledger'); bad++; }
if (ledger === null) { console.error('FAIL: Ben did not get the whole ledger'); bad++; }
if (bad) process.exit(1);
console.log('ok tests/sync_catchup_round_robin.net.mjs');
