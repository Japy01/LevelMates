// tests/war_sync.net.mjs: the guild's war list reaches everyone, also whoever logs in later; a member's war declaration
// stays at home; a sighting reaches the guild with its zone and waypoint
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.leave('Cris'); net.advance(5);
net.run('Ben', 'local _, ns = ...; ns.War.AddKiller("Malo Feo", { nt = "campea el cruce", kill = true })');
net.run('Ana', 'local _, ns = ...; ns.War.Declare("Los Rojos", "nos atacan")');
net.run('Ben', 'local _, ns = ...; ns.War.Declare("Los Azules")');
net.advance(3);
let got = net.run('Ana', 'local _, ns = ...; local k = ns.War.Killers()[1]; return k and (k.n .. "|" .. k.k .. "|" .. ns.War.Victims(k) .. "|" .. (k.nt or "")) or ""');
if (got !== 'Malo Feo|1|Ben|campea el cruce') fail('Ana sees:', got);
got = net.run('Ben', 'local _, ns = ...; local g = ns.War.Guilds(); return #g .. "|" .. (g[1] and g[1].n or "")');
if (got !== '1|Los Rojos') fail('Ben sees:', got);
// Cris logs in later, with Ben gone: Ana hands both lists over
net.leave('Ben'); net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(15);
got = net.run('Cris', 'local _, ns = ...; local k, g = ns.War.Killers()[1], ns.War.Guilds()[1]; return (k and (k.n .. "|" .. ns.War.Victims(k)) or "") .. "|" .. (g and g.n or "")');
if (got !== 'Malo Feo|Ben|Los Rojos') fail('Cris sees:', got);
// Cris meets the killer: Ana hears where, with a waypoint
net.run('Cris', 'STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos" }; STUB.Fire("PLAYER_TARGET_CHANGED")');
net.advance(5);   // a sighting waits 0-3 s first
got = net.run('Ana', 'for i = #STUB.printed, 1, -1 do local l = STUB.printed[i]; if l:find("Malo Feo", 1, true) and l:find("Cris", 1, true) then return l end end; return ""');
if (!got.includes('Mulgore') || !got.includes('|Haddon:LevelMates:way:1412:50.0:50.0|h')) fail('Ana heard:', got);
console.log('ok tests/war_sync.net.mjs');
