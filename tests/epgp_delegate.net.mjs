// Delegated automatic points keep the book chosen at the kill: dke posts EP, dka posts DKP, whatever the receiver's mode.
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';

const net = new Net(['Ana', 'Ben', 'Dani']);
for (const player of ['Ana', 'Ben', 'Dani']) {
  net.run(player, `local _, ns = ...
    STUB.guildRoles = { Ana=4, Ben=2, Dani=4 }
    ns.Roster.InvalidateGuildRoster()
    IsInRaid = function() return true end
    GetNumGroupMembers = function() return 3 end
    for i, name in ipairs({"Ana", "Ben", "Dani"}) do STUB.units["raid" .. i] = { name = name } end
    UnitIsGroupLeader = function(unit) return unit == "raid1" end`);
}
net.advance(5);
net.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.SetRules({boss=10,att=5}))');
net.advance(8);
// Ben's own mode is DKP: an EP request still posts EP
net.run('Ana', `local _, ns = ...
  assert(ns.Comm.Whisper("dke", { g="raidx", b=1, p=10, r="Boss", n="Ana,Ben,Dani" }, "Ben"))`);
net.advance(15);
assert.equal(net.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.Rules().mode ~= "epgp"); return ns.Loot.Balance("Dani")'), 0);
assert.equal(net.run('Ben', 'local _, ns = ...; return (ns.Epgp.Of("Dani"))'), 10);
// Ben's mode is EPGP: a DKP request still posts DKP
net.run('Ben', 'local _, ns = ...; assert(ns.LootRaid.SetRules({mode="epgp"})); assert(ns.LootRaid.Rules().mode == "epgp")');
net.advance(8);
net.run('Ana', `local _, ns = ...
  assert(ns.Comm.Whisper("dka", { g="raidx", b=2, p=10, r="Boss2", n="Ana,Ben,Dani" }, "Ben"))`);
net.advance(15);
assert.equal(net.run('Ben', 'local _, ns = ...; return ns.Loot.Balance("Dani")'), 10);
assert.equal(net.run('Ben', 'local _, ns = ...; return (ns.Epgp.Of("Dani"))'), 10);
console.log('ok delegated points keep their book');
