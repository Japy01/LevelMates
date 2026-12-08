// tests/loot_session_budget.net.mjs: the live loot session is never starved by the raid channel's record copies
// (review C1, 0.12.1). Both share the prefix's allowance on the server (10 at once, then 1 a second): a boss kill
// writes dozens of entries whose group copies would take every token for most of a minute, and the session's ls/lsp,
// refused with 3, waited 30 s. Now the comm queue sends group copies only with 4 tokens to spare and never while the
// session has messages waiting, and the session retries a throttled send after a second: a session opened 5 s after a
// big kill reaches the candidates within a few seconds; the copies all go in the end.
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';

const names = ['Ana', 'Ben'];
const net = new Net(names);
for (const n of names) {
  net.run(n, `local _, ns = ...
    STUB.guildRoles = { Ana = 1, Ben = 4 }
    ns.Roster.InvalidateGuildRoster()
    IsInGroup = function() return true end
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 2 end
    STUB.units.raid1 = { name = "Ana" }; STUB.units.raid2 = { name = "Ben" }
    UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end
    STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"; STUB.itemInfo[9101] = { q = 4, il = 66, loc = "INVTYPE_2HWEAPON" }`);
}
net.run('Ana', 'STUB.iAmOfficer = true');
net.group(names);
net.advance(35);
net.run('Ana', 'local _, ns = ...; assert(ns.LootRaid.SetRules({ mode = "epgp", boss = 10 })); assert(ns.Epgp.SetPrice(9101, 100))');
net.advance(15);
for (const n of names) net.run(n, 'STUB.inInstance = true; STUB.instanceName = "Molten Core"; STUB.Fire("ZONE_CHANGED_NEW_AREA")');
net.run('Ana', 'STUB.serverThrottle = true');
net.advance(15);   // the allowance full again

// a big kill: 45 EP entries at once
net.run('Ana', `local _, ns = ...
  ns.LootRaid.Start()
  local list = {}
  for i = 1, 45 do list[i] = "Pj" .. i end
  assert(ns.Epgp.PostAll(list, 10, 0, "ep", "Lucifron", { raid = ns.char.lootRaid.id, operation = ns.char.lootRaid.id .. ":boss:1" }) == 45)`);
net.advance(5);
// the master opens the session 5 s later: the card and its prices reach Ben within a few seconds
net.run('Ana', 'local _, ns = ...; assert(ns.LootSession.Open({ { id = 9101 } }))');
let at = null;
for (let i = 1; i <= 50 && at === null; i++) {
  net.advance(0.2);
  if (net.run('Ben', 'local _, ns = ...; return ns.LootSession.offer and ns.LootSession.PriceOf(9101, "main") == 100 and 1 or 0') === 1) at = i * 0.2;
}
assert.ok(at !== null && at <= 4, `the session and its prices reached Ben in ${at} s`);
// the copies still all go
net.advance(90);
assert.equal(net.run('Ben', 'local _, ns = ...; local n = 0; for _, r in ipairs(ns.Sync.List("le")) do n = n + 1 end; return n'), 45, 'every entry reached Ben');
console.log('ok tests/loot_session_budget.net.mjs');
