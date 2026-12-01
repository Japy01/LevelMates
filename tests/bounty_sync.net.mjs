// tests/bounty_sync.net.mjs: an officer's bounty reaches the guild (with its poster), a hunter's claim reaches the
// officers, the accepted DKP is written once and the hunter's head goes on the wall; whoever logs in later gets the
// bounties, claims and decisions (spec 2026-12-01-levelmates-war-list-design, phase 2)
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.leave('Cris'); net.advance(5);
// Ana (guild master) lists the killer and posts 300 gold + 25 DKP, once
net.run('Ana', 'local _, ns = ...; ns.War.AddKiller("Malo Feo", { c = "ROGUE" })');
net.advance(3);
net.run('Ana', 'local _, ns = ...; ns.Bounty.Post({ t = "p", n = "Malo Feo", go = 300, dk = 25, nt = "campea el cruce" })');
net.advance(3);
let got = net.run('Ben', 'local _, ns = ...; local b = ns.Bounty.List()[1]; local f = ns.WantedPoster.frame; return b and (b.n .. "|" .. b.go .. "|" .. b.dk .. "|" .. b.by .. "|" .. tostring(f and f:IsShown())) or ""');
if (got !== 'Malo Feo|300|25|Ana|true') fail('Ben sees:', got);
// Ben kills Malo on his target while fighting, and claims
net.run('Ben', 'STUB.units.target = { name = "Malo", surname = "Feo", player = true }; STUB.Fire("PLAYER_TARGET_CHANGED"); STUB.inCombat = true');
net.advance(1);
net.run('Ben', 'STUB.units.target.dead = true; STUB.inCombat = false');
net.advance(1);
got = net.run('Ben', 'return STUB.lastPopup or ""');
if (got !== 'LEVELMATES_BOUNTY_CLAIM') fail('Ben is offered:', got);
net.run('Ben', 'STUB.PressPopup(1)');
net.advance(3);
got = net.run('Ana', 'local _, ns = ...; local c = ns.Bounty.Claims()[1]; return c and (c.hunter .. "|" .. c.n .. "|" .. tostring(c.s)) or ""');
if (got !== 'Ben|Malo Feo|nil') fail('Ana sees the claim:', got);
// Ana accepts; accepting again writes nothing more
net.run('Ana', 'local _, ns = ...; local id = ns.Bounty.Claims()[1].id; ns.Bounty.Accept(id); ns.Bounty.Accept(id)');
net.advance(3);
got = net.run('Ben', 'local _, ns = ...; local w = ns.Feed.List()[1]; return ns.Loot.Balance("Ben") .. "|" .. #ns.Loot.Ledger("Ben") .. "|" .. #ns.Bounty.List() .. "|" .. ns.Bounty.Owed()[1].go .. "|" .. (w and (w.k .. ":" .. w.who .. ":" .. w.b) or "")');
if (got !== '25|1|0|300|bhd:Ben:Malo Feo') fail('Ben after the decision:', got);
got = net.run('Ana', 'local _, ns = ...; local w; for _, e in ipairs(ns.Feed.List()) do if e.k == "bhd" then w = e end end; return w and (w.who .. ":" .. w.b) or ""');
if (got !== 'Ben:Malo Feo') fail('Ana sees the head on the wall:', got);
// Cris logs in later, with Ben gone: Ana hands the claim and the decision over
net.leave('Ben'); net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', 'local _, ns = ...; local c = ns.Bounty.Claims()[1]; local h = ns.Bounty.Hunters()[1]; return (c and (c.hunter .. "|" .. tostring(c.s)) or "") .. "|" .. (h and (h.name .. ":" .. h.total) or "") .. "|" .. ns.Loot.Balance("Ben") .. "|" .. tostring(ns.WantedPoster.frame and ns.WantedPoster.frame:IsShown())');
if (got !== 'Ben|ok|Ben:1|25|nil') fail('Cris sees:', got);
console.log('ok tests/bounty_sync.net.mjs');
