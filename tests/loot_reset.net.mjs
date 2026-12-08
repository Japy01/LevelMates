// tests/loot_reset.net.mjs: a points reset is ordinary adjustment entries, so a guildmate still on 0.12.0 replays the
// same zero balances as one on this version (DKP and EPGP, with decimals from a decay).
import assert from 'node:assert/strict';
import { Net } from '../tools/lua-net.mjs';
import { oldRelease } from '../tools/old-release.mjs';

const names = ['Ana', 'Ben', 'Olga'];
const net = new Net(names, { dirs: { Olga: oldRelease('351f6aa') } });   // v0.12.0
for (const n of names) net.run(n, 'STUB.guildRoles = { Ana = 2, Ben = 4, Olga = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true');
net.advance(35);
net.run('Ana', `local _, ns = ...
  assert(ns.Loot.Post("Ben", 40, "adj", "inicio") and ns.Loot.Post("Olga", 25, "adj", "inicio"))
  assert(ns.Epgp.Post("Ben", 100, 30, "ep", "Lucifron") and ns.Epgp.Post("Olga", 55, 12, "ep", "Lucifron"))`);
net.advance(10);
net.run('Ana', `local _, ns = ...
  local p = ns.Sync.Put("le", "edecay1", { k = "decay", x = 10, at = GetServerTime() - 5, r = "decay" })
  assert(p)`);
net.advance(10);
const view = `local _, ns = ...
  local out = {}
  for _, n in ipairs({ "Ana", "Ben", "Olga" }) do
    local ep, gp = ns.Epgp.Of(n)
    out[#out + 1] = n .. ":" .. ns.Loot.Balance(n) .. ":" .. string.format("%.4f:%.4f", ep, gp)
  end
  return table.concat(out, ",")`;
const before = net.run('Olga', view);
assert.ok(before.includes('Ben:40:90.0000:27.0000') && before.includes('Olga:25:49.5000:10.8000'), 'Olga had the balances, decimals included: ' + before);
net.run('Ana', 'local _, ns = ...; assert(ns.LootReset.Reset("both", "net1") == 2)');
net.advance(20);
const zero = 'Ana:0:0.0000:0.0000,Ben:0:0.0000:0.0000,Olga:0:0.0000:0.0000';
for (const n of names) assert.equal(net.run(n, view), zero, `${n} sees everyone at 0`);
console.log('ok tests/loot_reset.net.mjs');
