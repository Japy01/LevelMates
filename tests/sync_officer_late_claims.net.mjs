// tests/sync_officer_late_claims.net.mjs: bounty claims made while no officer was online reach the officer who logs
// in later. Every hunter holds the others' claims (heard live) but may relay only their own (only an officer relays
// someone else's claim). A hunter who held claims they could not relay used to stay silent, so nobody answered the
// officer and the claims never reached him (0.11.0 answered with the hunter's own claims). A hunter who cannot answer
// for the whole type now whispers the records they own, without claiming the answer.
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const setup = (n) => `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Ben = { presence = 1 }, Cris = { presence = 1 } }
STUB.guildRoles = { Ana = 1 }   -- Ana leads the guild; Ben and Cris are hunters
ns.Roster.InvalidateGuildRoster()
local S = ns.Sync; local wc = S.Store("wc"); local now = GetServerTime()
if "${n}" ~= "Ana" then   -- both hunters hold both claims; Ana was offline when they were made
  for i, h in ipairs({ "Ben", "Cris" }) do
    local id = "b0b0b0b0." .. ns.NameKey(h) .. "." .. string.format("%x", 1000 + i)
    wc[id] = { t = "wc", id = id, o = h, v = now - 600, e = now + 86400 * 20, d = { b = "b0b0b0b0", n = "Enemy", z = "Zone", at = now - 600 } }
  end
end`;
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, setup(n));
net.advance(5);
const held = () => Number(net.run('Ana', 'local _, ns = ...; local n = 0; for _, r in pairs(ns.Sync.Store("wc")) do if not r.dead then n = n + 1 end end; return n'));
const claims = (who) => Number(net.run(who, `local _, ns = ...; local n = 0
  for _, s in ipairs(STUB.sent) do local k, f = ns.Comm.Decode(s.msg); if k == "hc" and f.t == "wc" then n = n + 1 end end; return n`));
net.run('Ana', 'local _, ns = ...; ns.Sync.Hello()');
net.advance(60);
const got = held();
console.log(`after Ana's hello she holds ${got} of 2 claims; hunters claimed the answer ${claims('Ben') + claims('Cris')} times`);
if (got !== 2) { console.error('FAIL: the officer did not get the claims made while he was offline'); process.exit(1); }
if (claims('Ben') + claims('Cris') > 0) { console.error('FAIL: a hunter claimed an answer they cannot give whole'); process.exit(1); }
console.log('ok tests/sync_officer_late_claims.net.mjs');
