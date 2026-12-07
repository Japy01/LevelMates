// tests/dkp_sync.net.mjs: the DKP variants over the guild (spec 2026-12-07): an officer's settings and a zero-sum
// award reach everyone; both officers applying the same week's decay before hearing each other (Ben's clock two
// seconds ahead) end with one mark and one entry per person on both; whoever logs in later gets the same balances
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true');
net.leave('Cris'); net.advance(5);
// Ana: DKP with zero-sum among the others and a 10% decay; last week Cris had 100 and got an item for 30 in a group of three
net.run('Ana', `local _, ns = ...
ns.LootRaid.SetRules({ mode = "dkp" }); ns.DkpRules.SetRules({ zeroSum = true, zeroWho = "others", decay = 10 })
STUB.items[9101] = "|cffa335ee|Hitem:9101::::::::60:::::::|h[Mandoble]|h|r"
IsInGroup = function() return true end; STUB.groupSize = 3; STUB.units.party1 = { name = "Ben" }; STUB.units.party2 = { name = "Cris" }
STUB.serverSkew = -7 * 86400   -- last week: the decay cuts the balances at this week's reset
ns.Loot.Post("Cris", 100, "adj", "inicio")
ns.Loot.Award(9101, "Cris", { cost = 30, proof = "manual" })
STUB.serverSkew = 0`);
net.advance(5);
const balances = 'local _, ns = ...; local LT = ns.Loot; return LT.Balance("Ana") .. "|" .. LT.Balance("Ben") .. "|" .. LT.Balance("Cris")';
let got = net.run('Ben', 'local _, ns = ...; local r = ns.DkpRules.Rules(); return tostring(r.zeroSum) .. "|" .. r.decay .. "|" .. ns.LootRaid.Rules().mode');
if (got !== 'true|10|dkp') fail('Ben has the settings:', got);
got = net.run('Ben', balances);
if (got !== '15|15|70') fail('Ben sees the shares:', got);
// both apply this week's decay before hearing each other; Ben's clock is two seconds ahead, so his copies are newer
net.run('Ana', 'local _, ns = ...; ns.DkpRules.ApplyDecay()');
net.run('Ben', 'local _, ns = ...; STUB.serverSkew = 2; ns.DkpRules.ApplyDecay()');
net.advance(5);
const view = `local _, ns = ...
local week = ns.Epgp.WeekStart()
local marks, entries, vs = 0, 0, {}
for _, r in ipairs(ns.Sync.List("ldd")) do marks = marks + 1; vs[#vs + 1] = r.v end
for _, name in ipairs({ "Ana", "Ben", "Cris" }) do
	local r = ns.Sync.Get("lk", ns.Loot.OperationId("dkpdecay:" .. week, name))
	if r then entries = entries + 1; vs[#vs + 1] = r.v end
end
local LT = ns.Loot
return marks .. "|" .. entries .. "|" .. LT.Balance("Ana") .. "|" .. LT.Balance("Ben") .. "|" .. LT.Balance("Cris") .. "|" .. table.concat(vs, ",")`;
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('1|3|14|14|63|')) fail('one mark, one entry each, the same copies on both:', a + ' / ' + b);
// Cris logs in later and gets the same
net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', view);
if (got !== a) fail('Cris catches up:', got + ' vs ' + a);
console.log('ok tests/dkp_sync.net.mjs');
