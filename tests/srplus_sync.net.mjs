// tests/srplus_sync.net.mjs: SR+ over the guild (spec 2026-12-07-levelmates-srplus-design, Pruebas: "Red"): an
// officer's settings (every option) reach everyone; in two rounds Cris reserves the sword, raiding with both officers, and what he reserved and
// took back before the lock is never written; both officers close the round at once, so both lock it and write its
// history before hearing each other (Ben's clock two seconds ahead, so his copies are newer), ending with one copy of
// each entry, the same on both; a roll with the bonus (lsu) written by the master after the first round spends it;
// in the third round both officers, Cris and Dan (who logs in later) work out the same bonus, spent and not
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris', 'Dan']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris', 'Dan']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4, Dan = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true; STUB.serverSkew = 2');
// Ana, Ben and Cris raid together (the lock writes the history of those in the group only)
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, `IsInGroup = function() return true end; STUB.groupSize = 3
local k = 0
for _, m in ipairs({ "Ana", "Ben", "Cris" }) do if m ~= "${n}" then k = k + 1; STUB.units["party" .. k] = { name = m } end end`);
net.leave('Dan'); net.advance(5);
// Ana: a roll, SR+ on, +15 a round, no cap, a switch loses it, 3 absences, rolling spends it, a tie to the higher bonus
net.run('Ana', `local _, ns = ...
assert(ns.LootRaid.SetRules({ mode = "roll" }) and ns.SrPlus.SetRules({ on = true, bonus = 15, cap = 0, per = "round", miss = "switch", grace = 3, spend = true, tie = "bonus" }))`);
net.advance(5);
let got = net.run('Ben', `local _, ns = ...; local r = ns.SrPlus.Rules()
return table.concat({ tostring(r.on), r.bonus, r.cap, r.per, r.miss, r.grace, tostring(r.spend), r.tie, ns.LootRaid.Rules().mode }, "|")`);
if (got !== 'true|15|0|round|switch|3|true|bonus|roll') fail('Ben has the settings:', got);
// two rounds: Cris reserves the axe and takes it back, then the sword; both officers close the round at once (the
// lock); Cris takes the sword back after it
for (let round = 1; round <= 2; round++) {
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
  net.advance(5);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Reserve(9103) and ns.Loot.Unreserve(9103) and ns.Loot.Reserve(9101), "Cris reserves")');
  net.advance(10);
  got = net.run('Ben', 'local _, ns = ...; local n = 0; for _, r in ipairs(ns.Sync.List("lrh")) do if r.d.n == "Cris" then n = n + 1 end end; return n');
  if (got !== (round - 1)) fail(`round ${round}: nothing written before the lock:`, got);
  net.run('Ana', 'local _, ns = ...; assert(ns.Loot.CloseReserves())');
  net.run('Ben', 'local _, ns = ...; assert(ns.Loot.CloseReserves())');
  net.advance(5);
  net.run('Cris', 'local _, ns = ...; assert(ns.Loot.Unreserve(9101))');
  net.advance(5);
  // after the first round the master gives the sword away and Cris had rolled with his bonus for it
  if (round === 1) { net.run('Ana', 'local _, ns = ...; assert(ns.SrPlus.Spend("Cris", 9101, "sNet1"))'); net.advance(5); }
}
// the third round: nobody has reserved yet
net.run('Ana', 'local _, ns = ...; assert(ns.Loot.OpenReserves())');
net.advance(5);
const view = `local _, ns = ...
local SP = ns.SrPlus
local list, uses = {}, {}
for _, r in ipairs(ns.Sync.List("lrh")) do
	assert((r.d.n == "Cris" and r.d.i == 9101 or r.d.i == 0 and r.d.n ~= "Cris") and r.d.pd:sub(1, 1) == "r", "only the sword, in a round; the officers there with none")
	if r.d.n == "Cris" then list[#list + 1] = r.id .. "@" .. r.v end
end
for _, r in ipairs(ns.Sync.List("lsu")) do uses[#uses + 1] = r.id .. "@" .. r.v end
table.sort(list)
local r = SP.Rules(); r.spend = false
return SP.Bonus("Cris", 9101) .. "|" .. SP.Bonus("Cris", 9101, r) .. "|" .. #list .. "|" .. table.concat(list, ",") .. "|" .. table.concat(uses, ",")`;
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('15|30|2|')) fail('spent after the first round: 15, else 30; two entries, the same copies on both officers:', a + ' / ' + b);
got = net.run('Cris', view);
if (got !== a) fail('Cris works out the same:', got + ' vs ' + a);
// Dan logs in later and gets the same
net.join('Dan');
net.run('Dan', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(40);   // one more record type (llk) to catch up on
got = net.run('Dan', view);
if (got !== a) fail('Dan catches up:', got + ' vs ' + a);
console.log('ok tests/srplus_sync.net.mjs');
