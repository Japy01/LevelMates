// tests/sk_sync.net.mjs: the SK list over the guild (spec 2026-12-08-levelmates-sk-info-design, Pruebas: "dos oficiales
// que escriben a la vez convergen"): Ana's settings (every option) and the list reach everyone; a long reset travels as
// several records (and as blobs); then both officers write at the same moment without hearing each other (Ana moves
// and wins in the main list, Ben moves, wins in the off-spec list and adds; Ben's clock two seconds ahead), Ana cancels
// a win Ben wrote before she hears it; everyone ends with the same two lists, and Dan, who logs in later, replays the same
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris', 'Dan']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris', 'Dan']) net.run(n, 'STUB.guildRoles = { Ana = 1, Ben = 2, Cris = 4, Dan = 4 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.run('Ana', 'STUB.iAmOfficer = true'); net.run('Ben', 'STUB.iAmOfficer = true; STUB.serverSkew = 2');
net.leave('Dan'); net.advance(5);
// Ana: SK, two lists, the winner drops past the present only, newcomers at the bottom, no automatic entry; 50 raiders and the four of them
net.run('Ana', `local _, ns = ...
assert(ns.LootRaid.SetRules({ mode = "sk" }) and ns.SuicideKings.SetRules({ lists = "two", drop = "present", newcomers = "bottom", auto = false }))
for i = 1, 50 do assert(ns.SuicideKings.Add(string.format("Raider%02d", i))) end
for _, n in ipairs({ "Dan", "Cris", "Ben", "Ana" }) do assert(ns.SuicideKings.Add(n)) end`);
net.advance(80);   // 56 records through the guild channel's pace
let got = net.run('Ben', `local _, ns = ...; local r = ns.SuicideKings.Rules()
return table.concat({ ns.LootRaid.Rules().mode, r.lists, r.drop, r.newcomers, tostring(r.auto), #ns.SuicideKings.List() }, "|")`);
if (got !== 'sk|two|present|bottom|false|54') fail('Ben has the settings and the list:', got);
// a reset in alphabetical order: 54 names, more than one record
net.run('Ana', 'local _, ns = ...; assert(ns.SuicideKings.Reset("alpha"))');
net.advance(10);
got = net.run('Cris', `local _, ns = ...; local n = 0; for _, r in ipairs(ns.Sync.List("lsk")) do if r.d.k == "reset" then n = n + 1 end end
local l = ns.SuicideKings.List(); return n .. "|" .. l[1] .. "|" .. l[#l]`);
if (got !== '4|Ana|Raider50') fail('the reset reached Cris (two records a list, two lists):', got);
// at the same moment: Ana moves Dan to the top and gives Cris a main win (raid: Ana, Cris, Raider05); Ben moves Ana
// down, gives Dan an off-spec win (with everyone present) and adds Eva
net.run('Ana', `local _, ns = ...
IsInGroup = function() return true end; STUB.groupSize = 3; STUB.units.party1 = { name = "Cris" }; STUB.units.party2 = { name = "Raider05" }
assert(ns.SuicideKings.Move("Dan", "main", 1))
assert(ns.SuicideKings.Won("Cris", 9101, "aNetA1", "main"))`);
net.run('Ben', `local _, ns = ...
assert(ns.SuicideKings.Move("Ana", "main", 10))
assert(ns.SuicideKings.Won("Dan", 9102, "aNetB1", "os"))
assert(ns.SuicideKings.Won("Raider01", 9103, "aNetB2", "main"))
assert(ns.SuicideKings.Add("Eva"))`);
// Ana cancels Ben's Raider01 win before she has heard it: her withdrawal is older than his win (his clock is ahead), and
// an officer holding both writes it again, newer, so it reaches everyone
net.run('Ana', 'local _, ns = ...; assert(ns.SuicideKings.Unwon("Raider01", 9103, "aNetB2"))');
net.advance(10);
const view = `local _, ns = ...; local K = ns.SuicideKings; K.Invalidate()
local w = K.LastWin("Cris")
return table.concat(K.List("main"), ",") .. "#" .. table.concat(K.List("os"), ",") .. "#" .. (w and w.i or "-") .. "#" .. tostring(K.WinOf("aNetB2") == nil)`;
const a = net.run('Ana', view), b = net.run('Ben', view), c = net.run('Cris', view);
if (a !== b || a !== c) fail('the same lists everywhere:', `\nAna  ${a}\nBen  ${b}\nCris ${c}`);
const [main, os, last, withdrawn] = a.split('#');
// main: Dan to the top (Ana); Cris past the present only (Ana and Raider05): Raider05 moves up into Cris's place, Cris
// takes Raider05's, the absent keep theirs; Ana to place 10 (Ben); Eva at the bottom (Ben); Raider01's win withdrawn. Off-spec: Eva added, then Dan's win (Ben's same second: adds sort before wins by id), nobody present known
const raiders = n => Array.from({ length: n }, (_, i) => 'Raider' + String(i + 1).padStart(2, '0'));
const wantMain = ['Dan', 'Ben', 'Raider05', 'Raider01', 'Raider02', 'Raider03', 'Raider04', 'Cris', 'Raider06', 'Ana', ...raiders(50).slice(6), 'Eva'].join(',');
const wantOs = ['Ana', 'Ben', 'Cris', ...raiders(50), 'Eva', 'Dan'].join(',');
if (main !== wantMain) fail('the main list:', `\n${main}\nwant\n${wantMain}`);
if (os !== wantOs) fail('the off-spec list:', `\n${os}\nwant\n${wantOs}`);
if (last !== '9101' || withdrawn !== 'true') fail('Cris won the sword; the withdrawn win stays withdrawn:', a);
// Dan logs in later and replays the same
net.join('Dan');
net.run('Dan', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(60);
got = net.run('Dan', view);
if (got !== a) fail('Dan catches up:', `\n${got}\nvs\n${a}`);
console.log('ok tests/sk_sync.net.mjs');
