// A raid leader who is not an officer, with a "Name Surname" member (Forever's surnames; block 4 made the group's
// names full): the present ones' dka carries the full name and the officer accepts it (one space in a name, the raid
// unit matched by its name and surname), posts the boss points once and acks with dkk, so the request stops rotating.
// The wire schema of dka is unchanged: only the receiver's checks.
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';

const names = ['Ana', 'Ben', 'Cris'];
const net = new Net(names);
for (const player of names) {
  net.run(player, `local _, ns = ...
    STUB.guildMembers["Dani Ruiz"] = true
    STUB.guildRoles = { Ana=4, Ben=2, Cris=4, ["Dani Ruiz"]=4 }
    ns.Roster.InvalidateGuildRoster()
    IsInGroup = function() return true end
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 4 end
    STUB.units.raid1 = { name = "Ana" }; STUB.units.raid2 = { name = "Ben" }; STUB.units.raid3 = { name = "Cris" }
    STUB.units.raid4 = { name = "Dani", surname = "Ruiz" }
    UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end`);
}
net.advance(35);
net.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.SetRules({ mode = "dkp", boss = 10, att = 5 }))');
net.advance(10);
const raidId = net.run('Ana', `local _, ns = ...
  STUB.inInstance = true; STUB.instanceName = "Molten Core"
  STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
  local r = ns.char.lootRaid
  local a = ns.char.lootAutomaticAwards[r.id .. ":boss:1"]
  assert(a and table.concat(a.names, ",") == "Ana,Ben,Cris,Dani Ruiz", "the full name in the request: " .. table.concat(a and a.names or {}, ","))
  STUB.inInstance = false
  ns.Fire("LM_ANNOUNCED")
  return r.id`);
net.advance(10);
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Dani Ruiz")'), 10, 'the officer posted the surnamed member');
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Cris")'), 10, 'and the others');
assert.equal(net.run('Ana', `local _, ns = ...; return ns.char.lootAutomaticAwards["${raidId}:boss:1"] == nil and 1 or 0`), 1, 'dkk cleared the request: no more rotation');
// a later retry writes nothing twice
net.run('Ana', 'local _, ns = ...; ns.Fire("LM_ANNOUNCED")');
net.advance(40);
assert.equal(net.run('Ben', `local _, ns = ...
  local n = 0
  for _, rec in ipairs(ns.Sync.List("lk")) do if rec.d.w == "Dani Ruiz" then n = n + 1 end end
  return n`), 1, 'one entry');
// still refused: a name with two spaces, and a name not in the raid
net.run('Ana', `local _, ns = ...
  assert(ns.Comm.Whisper("dka", { g = "${raidId}", b = 2, p = 10, r = "Magmadar", n = "Ana,Ben,Cris,Dani Ruiz Gil" }, "Ben"))
  assert(ns.Comm.Whisper("dka", { g = "${raidId}", b = 3, p = 10, r = "Gehennas", n = "Ana,Ben,Cris,Eva Sol" }, "Ben"))`);
net.advance(10);
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Cris")'), 10, 'both refused whole');
console.log('ok a surnamed member: the officer posts the present points once and acks');
