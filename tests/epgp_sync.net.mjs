// tests/epgp_sync.net.mjs: the EPGP book over the guild (spec 2026-12-06): two officers' entries, rules and
// special prices reach everyone; both officers applying the same week's decay before hearing each other leave a
// single decay; whoever logs in later gets the same EP, GP and PR
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true');
net.leave('Cris'); net.advance(5);
// Ana switches to EPGP and posts; Ben posts and sets a price
// the entries are written the week before: a decay does not touch entries after its reset
net.run('Ana', 'local _, ns = ...; ns.LootRaid.SetRules({ mode = "epgp" }); STUB.serverSkew = -7 * 86400; ns.Epgp.Post("Cris", 100, 0, "ep", "Lucifron"); ns.Epgp.Post("Ben", 50, 0, "ep", "Lucifron"); STUB.serverSkew = 0');
net.advance(3);
net.run('Ben', 'local _, ns = ...; STUB.serverSkew = -7 * 86400; ns.Epgp.Post("Cris", 0, 30, "gp", "Casco", { item = 9102, response = "main" }); STUB.serverSkew = 0; ns.Epgp.SetPrice(9101, 120)');
net.advance(3);
let got = net.run('Ana', 'local _, ns = ...; local ep, gp = ns.Epgp.Of("Cris"); return ns.LootRaid.Rules().mode .. "|" .. ep .. "|" .. gp .. "|" .. tostring(ns.Epgp.SpecialPrice(9101))');
if (got !== 'epgp|100|30|120') fail('Ana sees:', got);
// both apply this week's decay before hearing each other
net.run('Ana', 'local _, ns = ...; ns.Epgp.ApplyDecay()');
net.run('Ben', 'local _, ns = ...; ns.Epgp.ApplyDecay()');
net.advance(5);
const view = 'local _, ns = ...; local n = 0; for _, r in ipairs(ns.Sync.List("le")) do if r.d.k == "decay" then n = n + 1 end end; local ep, gp, pr = ns.Epgp.Of("Cris"); return n .. "|" .. string.format("%.1f|%.1f|%.4f", ep, gp, pr)';
const a = net.run('Ana', view), b = net.run('Ben', view);
if (a !== b || !a.startsWith('1|90.0|27.0|')) fail('one decay on both, the same balances:', a + ' / ' + b);
// Cris logs in later and gets the same
net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', view);
if (got !== a) fail('Cris catches up:', got + ' vs ' + a);
got = net.run('Cris', 'local _, ns = ...; return ns.LootRaid.Rules().mode .. "|" .. tostring(ns.Epgp.SpecialPrice(9101))');
if (got !== 'epgp|120') fail('Cris has the rules and prices:', got);
console.log('ok tests/epgp_sync.net.mjs');
