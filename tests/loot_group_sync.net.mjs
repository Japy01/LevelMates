// tests/loot_group_sync.net.mjs: loot records over the raid channel inside an instance (0.12.1). The guild channel is
// closed inside (code 11), so what the leader writes there waits for the exit; the raid channel is open, so each
// loot record also goes to the group at once: the raid members see their points straight away, the guildmate outside
// gets them once the leader leaves (once, no duplicates), and everyone ends with the same balances. A stranger in the
// raid applies nothing and is not heard; other types never go to the group; the server's allowance holds (a boss
// kill writes dozens of entries at once); a fight holds the group copies (lost in combat) and a lockdown (11) retries
// them; a member who reloads inside asks the group and the leader whispers tonight's records. Olga runs 0.12.0: she
// ignores the raid channel's records (as before, she gets them after the exit) and nothing breaks.
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';
import { oldRelease } from '../tools/old-release.mjs';

const names = ['Ana', 'Ben', 'Cris', 'Zed', 'Olga'];
const raid = ['Ana', 'Ben', 'Zed', 'Olga'];
const net = new Net(names, { dirs: { Olga: oldRelease('351f6aa') } });   // v0.12.0
for (const n of names) {
  net.run(n, `local _, ns = ...
    STUB.guildRoles = { Ana = 1, Ben = 4, Cris = 4, Olga = 4 }
    if STUB.player.name == "Zed" then STUB.guildMembers = { Zed = true }; STUB.player.guild = "Otra"   -- another guild
    else STUB.guildMembers.Zed = nil end
    ns.Roster.InvalidateGuildRoster()`);
}
net.run('Ana', 'STUB.iAmOfficer = true');
for (const n of raid) {
  net.run(n, `local _, ns = ...
    IsInGroup = function() return true end
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 4 end
    for i, name in ipairs({ "Ana", "Ben", "Zed", "Olga" }) do STUB.units["raid" .. i] = { name = name } end
    UnitIsGroupLeader = function(unit) return unit == "raid1" or (unit == "player" and STUB.player.name == "Ana") end`);
}
net.group(raid);
net.advance(35);   // heartbeats: everyone knows everyone
net.run('Ana', 'local _, ns = ...; assert(ns.LootRaid.SetRules({ mode = "dkp", boss = 10, att = 5 }))');
net.advance(10);
assert.equal(net.run('Cris', 'local _, ns = ...; return ns.LootRaid.Rules().boss'), 10, 'the rules reached Cris');

const raidSends = (who) => net.run(who, `local n = 0
  for _, s in ipairs(STUB.sent) do if s.chatType == "RAID" then n = n + 1 end end
  return n`);
const balance = (who, of) => net.run(who, `local _, ns = ...; return ns.Loot.Balance("${of}")`);

// everyone in the raid goes in; Cris stays outside
for (const n of raid) net.run(n, 'STUB.inInstance = true; STUB.instanceName = "Molten Core"; STUB.Fire("ZONE_CHANGED_NEW_AREA")');
net.advance(3);

// a non-loot record written inside never goes to the group
const before = raidSends('Ana');
net.run('Ana', 'local _, ns = ...; assert(ns.Sync.Put("ask", "q1", { x = "hola", c = "WARRIOR" }))');
net.advance(3);
assert.equal(raidSends('Ana'), before, 'a question is not a loot record: nothing to the raid');

// the boss dies in combat: nothing goes to the group during the fight (it would be lost)
net.run('Ana', 'STUB.inCombat = true; STUB.Fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)');
net.advance(3);
assert.equal(raidSends('Ana'), before, 'held while I am in combat');
assert.equal(balance('Ben', 'Ben'), 0, 'not yet');
// out of combat: the entries reach the raid at once; Cris outside sees nothing yet (the guild copy waits)
net.run('Ana', 'STUB.inCombat = false; STUB.Fire("PLAYER_REGEN_ENABLED")');
net.advance(3);
assert.equal(balance('Ben', 'Ben'), 10, 'Ben sees his boss points inside the raid');
assert.equal(net.run('Ben', `for _, l in ipairs(STUB.printed) do if l:find("+10 DKP · Lucifron", 1, true) then return 1 end end; return 0`), 1, 'and is told so (his points notice)');
assert.equal(balance('Ben', 'Ana'), 10, 'and the leader\'s');
assert.equal(balance('Cris', 'Ben'), 0, 'Cris, outside, does not have them yet');
assert.equal(balance('Olga', 'Olga'), 0, 'Olga, on 0.12.0, ignores the raid channel\'s records');
assert.equal(net.run('Zed', 'local _, ns = ...; return #ns.Sync.List("lk")'), 0, 'the stranger applies nothing');

// a stranger in the raid writing a loot record over the raid channel is not heard
net.run('Zed', `local _, ns = ...
  local f = { w = "Zed", p = 500, k = "adj", r = "yo mismo", id = "kzed1", v = GetServerTime(), e = GetServerTime() + 86400 }
  C_ChatInfo.SendAddonMessage(ns.Comm.PREFIX, ns.Comm.Encode("lk", f), "RAID")`);
net.advance(1);
assert.equal(balance('Ben', 'Zed'), 10, 'Zed\'s own entry is not applied (only the boss points the leader wrote)');

// a lockdown (11) on the raid channel: the group copies wait and go when it lifts
net.run('Ana', 'STUB.lockdown = true; local _, ns = ...; ns.Loot.Post("Ben", 7, "adj", "a mano", { raid = ns.char.lootRaid.id })');
net.advance(2);
assert.equal(balance('Ben', 'Ben'), 10, 'held under the lockdown');
net.run('Ana', 'STUB.lockdown = false');
net.advance(2);
assert.equal(balance('Ben', 'Ben'), 17, 'sent when the lockdown lifts');

// a boss kill of a big raid writes dozens of entries at once: never past the allowance (10 at once, then 1 a second)
const start = raidSends('Ana');
net.run('Ana', `local _, ns = ...
  local list = {}
  for i = 1, 30 do list[i] = "Pj" .. i end
  assert(ns.Loot.PostAll(list, 10, "boss", "Garr", { raid = ns.char.lootRaid.id, operation = ns.char.lootRaid.id .. ":boss:2" }) == 30)`);
const counts = [];
for (let i = 0; i < 150; i++) { net.advance(0.2); counts.push(raidSends('Ana') - start - counts.reduce((a, b) => a + b, 0)); }
let total = 0;
counts.forEach((c, i) => {
  total += c;
  assert.ok(total <= 10 + (i + 1) * 0.2 + 1e-9, `at ${(i + 1) * 0.2}s ${total} sent: past the allowance`);
});
assert.equal(total, 30, 'all thirty went in the end');
assert.equal(balance('Ben', 'Pj30'), 10, 'Ben has them all');

// a member who reloads inside asks the group; the leader whispers tonight's records
net.leave('Ben');
net.run('Ana', 'local _, ns = ...; ns.Loot.Post("Ben", 3, "adj", "mientras recarga", { raid = ns.char.lootRaid.id })');
net.advance(3);
net.join('Ben');
assert.equal(balance('Ben', 'Ben'), 17, 'Ben missed it while loading');
net.run('Ben', 'STUB.Fire("PLAYER_ENTERING_WORLD", false, true)');
net.advance(15);
assert.equal(balance('Ben', 'Ben'), 20, 'the leader handed it to him inside');
assert.equal(net.run('Zed', 'local _, ns = ...; return #ns.Sync.List("lk")'), 0, 'still nothing on the stranger');

// the leader leaves the instance: the guild copies go out, Cris gets them, once; everyone agrees
for (const n of raid) net.run(n, 'STUB.inInstance = false; STUB.Fire("ZONE_CHANGED_NEW_AREA")');
net.advance(90);
const sums = `local _, ns = ...
  local n, t = 0, 0
  for _, r in ipairs(ns.Sync.List("lk")) do n = n + 1; t = t + r.d.p end
  return n .. "|" .. t .. "|" .. ns.Loot.Balance("Ana") .. "|" .. ns.Loot.Balance("Ben") .. "|" .. ns.Loot.Balance("Pj7")`;
const a = net.run('Ana', sums);
assert.equal(a, '36|350|10|20|10', 'the leader\'s book');
assert.equal(net.run('Ben', sums), a, 'Ben agrees');
assert.equal(net.run('Cris', sums), a, 'Cris got them after the exit');
assert.equal(net.run('Olga', sums), a, 'Olga too');
const guildLk = net.run('Ana', 'local _, ns = ...; return ns.Comm.sentKinds.lk or 0');
assert.equal(guildLk, 36, 'each entry went to the guild once');
console.log('ok tests/loot_group_sync.net.mjs');
