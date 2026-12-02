// tests/sync_own_records_steady.net.mjs: handing over my own records (as a member who cannot answer for a whole type)
// costs nothing once the asker has them. No officer is online; six hunters made 20 bounty claims each, which everyone
// heard live, and Zed (offline) made 5 that only Ben, Cris and Dan heard. Nobody online may hand on Zed's claims, so
// the bounty-claim summaries of the two halves never match, and on every hello each hunter of the other half
// whispered all its own claims again: ~360 whispers every 10 minutes, growing with hunters x claims x hellos. Now I
// remember, per guildmate, which of my own records I handed over and send them again only when they changed (or the
// hand-over did not get through, or I have not heard from that guildmate for 20 minutes).
import { Net } from '../tools/lua-net.mjs';
const names = ['Ben', 'Cris', 'Dan', 'Eva', 'Fio', 'Gus'];
const net = new Net(names);
const hunters = names.concat(['Zed']);
names.forEach((n, ci) => net.run(n, `local _, ns = ...
STUB.guildMembers.Ana = true; STUB.guildMembers.Zed = true
STUB.memberInfo = {}; for _, m in ipairs({ ${names.map(x => JSON.stringify(x)).join(',')} }) do STUB.memberInfo[m] = { presence = 1 } end
STUB.guildRoles = { Ana = 1 }
ns.Roster.InvalidateGuildRoster()
math.randomseed(${ci} + 3)
local wc = ns.Sync.Store("wc"); local now = GetServerTime()
for hi, h in ipairs({ ${hunters.map(x => JSON.stringify(x)).join(',')} }) do
  local k = (h == "Zed") and 5 or 20
  if not (h == "Zed" and ("${n}" == "Eva" or "${n}" == "Fio" or "${n}" == "Gus")) then
    for i = 1, k do local id = "b0b0b0b0." .. ns.NameKey(h) .. "." .. string.format("%x", 1000 + i)
      wc[id] = { t = "wc", id = id, o = h, v = now - 6000 + hi * 100 + i, e = now + 86400 * 20, d = { b = "b0b0b0b0", n = "Enemy", z = "Zone", at = now - 6000 } } end
  end
end`));
net.advance(5);
const whispers = n => Number(net.run(n, `local _, ns = ...; local c = 0; for _, s in ipairs(STUB.sent) do if s.chatType == "WHISPER" and ns.Comm.Decode(s.msg) == "wc" then c = c + 1 end end; return c`));
const total = () => names.reduce((a, n) => a + whispers(n), 0);
net.advance(600);
const first = total();
net.advance(1200);   // two more rounds of hellos (every 10-12 minutes)
const steady = total() - first;
console.log(`first 10 minutes: ${first} claim whispers; the next 20 minutes: ${steady}`);
if (steady > 10) { console.error('FAIL: every hello still re-whispers the hunters\' own claims'); process.exit(1); }
console.log('ok tests/sync_own_records_steady.net.mjs');
