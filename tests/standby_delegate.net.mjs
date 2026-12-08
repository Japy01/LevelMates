// The bench with a raid leader who is not an officer (spec 2026-12-08-levelmates-standby-design, decision 4): the
// leader's client keeps the list and sends the bench's entries in dkb (dka's shape plus the book), apart from the
// present ones' dka. An officer on an older version ignores dkb and never acks it, so the rotation reaches an officer
// on this version, who posts the bench's entries once (their own operation id) and acks with dkbk; the old officer's
// dkk for the present ones never clears the bench's request. The close sends the bench's attendance the same way.
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';

const names = ['Ana', 'Ben', 'Cris', 'Dani', 'Eva'];
const net = new Net(names);
for (const player of names) {
  net.run(player, `local _, ns = ...
    STUB.guildRoles = { Ana=4, Ben=2, Cris=2, Dani=4, Eva=4 }
    ns.Roster.InvalidateGuildRoster()
    if STUB.player.name ~= "Eva" then
      IsInGroup = function() return true end
      IsInRaid = function() return true end
      GetNumGroupMembers = function() return 4 end
      for i, name in ipairs({"Ana", "Ben", "Cris", "Dani"}) do STUB.units["raid" .. i] = { name = name } end
      UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end
    end`);
}
// Ben runs an older version: dkb and dkbk mean nothing to it (unknown kinds are dropped, as an old client does)
net.run('Ben', 'local _, ns = ...; ns.Comm.SCHEMA.dkb = nil; ns.Comm.SCHEMA.dkbk = nil');
net.advance(35);   // heartbeats: everyone knows everyone has the addon (Eva online, the officers reachable)
net.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.SetRules({ mode = "dkp", boss = 10, att = 5 }))');
net.advance(10);
assert.equal(net.run('Ana', 'local _, ns = ...; return ns.LootRaid.Rules().boss'), 10, 'the rules reached the leader');

// the leader, not an officer, keeps the raid's list: Eva waits outside
net.run('Ana', `local _, ns = ...
  assert(ns.Standby.CanEdit() and not ns.Roster.IAmOfficer())
  assert(ns.Standby.Add("Eva") == "Eva", "the leader puts Eva on the bench")
  STUB.inInstance = true; STUB.instanceName = "Molten Core"
  STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
  local p = ns.char.lootAutomaticAwards
  local r = ns.char.lootRaid
  assert(p[r.id .. ":boss:1"] and p[r.id .. ":boss:1:bench"], "two requests wait: the present ones and the bench")
  assert(p[r.id .. ":boss:1:bench"].names[1] == "Eva" and p[r.id .. ":boss:1:bench"].points == 10)
  STUB.inInstance = false
  ns.Fire("LM_ANNOUNCED")   -- out of the instance: a heartbeat retries what waits`);
// the first round: both requests go to Ben (the first officer by name); he posts the present ones only
net.advance(10);
const raidId = net.run('Ana', 'local _, ns = ...; return ns.char.lootRaid.id');
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Dani")'), 10, 'the old officer posted the present ones');
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Eva")'), 0, 'the old officer ignored dkb');
assert.equal(net.run('Ana', `local _, ns = ...; local p = ns.char.lootAutomaticAwards
  return (p["${raidId}:boss:1"] == nil and p["${raidId}:boss:1:bench"] ~= nil) and 1 or 0`), 1, 'dkk cleared the present request only');
// the next round (30 s later, at a heartbeat) reaches Cris, on this version: she posts the bench's entry once and acks
net.advance(25);
net.run('Ana', 'local _, ns = ...; ns.Fire("LM_ANNOUNCED")');
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Eva")'), 0, 'not before the 30 s are up');
net.advance(6);
net.run('Ana', 'local _, ns = ...; ns.Fire("LM_ANNOUNCED")');
net.advance(10);
assert.equal(net.run('Cris', 'local _, ns = ...; return ns.Loot.Balance("Eva")'), 10, 'the new officer posted the bench');
assert.equal(net.run('Ana', `local _, ns = ...; return ns.char.lootAutomaticAwards["${raidId}:boss:1:bench"] == nil and 1 or 0`), 1, 'dkbk cleared the bench request');
net.advance(70);
for (const player of names) {
  assert.equal(net.run(player, `local _, ns = ...
    local n, by = 0, nil
    for _, rec in ipairs(ns.Sync.List("lk")) do if rec.d.w == "Eva" then n = n + 1; by = rec.o end end
    assert(by == nil or by == "Cris", "written by Cris: " .. tostring(by))
    return n`), 1, `one bench entry for Eva on ${player}'s client`);
}
assert.equal(net.run('Cris', `local _, ns = ...
  local id = ns.Loot.OperationId("${raidId}:boss:1:bench", "Eva")
  local rec = ns.Sync.Get("lk", id)
  return rec and rec.d.r or ""`), 'Bench · Lucifron', 'its own operation id and reason');
console.log('ok an older officer ignores dkb; a newer one posts the bench once and acks');

// the close: the bench's attendance goes the same way (the round may start at either officer)
net.run('Ana', 'local _, ns = ...; assert(ns.LootRaid.Stop()); assert(ns.char.lootRaid == nil and #ns.Standby.List() == 0, "closed: no list")');
for (let i = 0; i < 3; i++) { net.advance(31); net.run('Ana', 'local _, ns = ...; ns.Fire("LM_ANNOUNCED")'); }
net.advance(10);
assert.equal(net.run('Cris', 'local _, ns = ...; return ns.Loot.Balance("Eva")'), 15, 'the bench attendance');
assert.equal(net.run('Cris', 'local _, ns = ...; return ns.Loot.Balance("Dani")'), 15, 'the present attendance');
assert.equal(net.run('Ana', 'local _, ns = ...; return next(ns.char.lootAutomaticAwards) == nil and 1 or 0'), 1, 'nothing left to send');
console.log('ok the bench attendance is delegated too');

// A bench player swaps into the raid before the leader leaves the instance (the review's case): the leader decided at
// the kill, so the officer posts Eva's boss-1 bench entry and Dani's present entry (Dani has left the group) once each
// and acks both; the group as it is when the request arrives refuses neither.
{
  const net2 = new Net(names);
  for (const player of names) {
    net2.run(player, `local _, ns = ...
      STUB.guildRoles = { Ana=4, Ben=2, Cris=4, Dani=4, Eva=4 }
      ns.Roster.InvalidateGuildRoster()
      if STUB.player.name ~= "Eva" then
        IsInGroup = function() return true end
        IsInRaid = function() return true end
        GetNumGroupMembers = function() return 4 end
        for i, name in ipairs({"Ana", "Ben", "Cris", "Dani"}) do STUB.units["raid" .. i] = { name = name } end
        UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end
      end`);
  }
  net2.advance(35);
  net2.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.SetRules({ mode = "dkp", boss = 10, att = 5 }))');
  net2.advance(10);
  const rid = net2.run('Ana', `local _, ns = ...
    assert(ns.Standby.Add("Eva") == "Eva")
    STUB.inInstance = true; STUB.instanceName = "Molten Core"
    STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
    return ns.char.lootRaid.id`);
  // Eva swaps in for Dani before leaving the instance
  for (const player of ['Ana', 'Ben', 'Cris', 'Eva']) {
    net2.run(player, `local _, ns = ...
      IsInGroup = function() return true end
      IsInRaid = function() return true end
      GetNumGroupMembers = function() return 4 end
      for i, name in ipairs({"Ana", "Ben", "Cris", "Eva"}) do STUB.units["raid" .. i] = { name = name } end
      UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end`);
  }
  net2.run('Dani', 'local _, ns = ...; IsInRaid = function() return false end; GetNumGroupMembers = function() return 0 end; STUB.units = {}');
  net2.run('Ana', 'local _, ns = ...; STUB.Fire("GROUP_ROSTER_UPDATE"); STUB.inInstance = false; ns.Fire("LM_ANNOUNCED")');
  for (let i = 0; i < 4; i++) { net2.advance(31); net2.run('Ana', 'local _, ns = ...; ns.Fire("LM_ANNOUNCED")'); }
  net2.advance(10);
  assert.equal(net2.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Eva")'), 10, 'Eva: the boss-1 bench entry');
  assert.equal(net2.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Dani")'), 10, 'Dani: the present entry, though she left');
  assert.equal(net2.run('Ben', `local _, ns = ...
    local n = 0
    for _, rec in ipairs(ns.Sync.List("lk")) do if rec.d.w == "Eva" or rec.d.w == "Dani" then n = n + 1 end end
    return n`), 2, 'once each');
  assert.equal(net2.run('Ana', 'local _, ns = ...; return next(ns.char.lootAutomaticAwards or {}) == nil and 1 or 0'), 1, 'both acked');
  assert.equal(net2.run('Ben', `local _, ns = ...; return ns.Sync.Get("lk", ns.Loot.OperationId("${rid}:boss:1:bench", "Eva")) and 1 or 0`), 1, 'its bench id');
  console.log('ok a bench player who swaps in: both entries posted once and acked');
}
