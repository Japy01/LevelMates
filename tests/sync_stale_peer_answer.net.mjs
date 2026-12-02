// tests/sync_stale_peer_answer.net.mjs: a stale guildmate answering first does not keep the better copy from being
// asked. Nil logs in; Ana (logged in a moment ago, not caught up herself) and Bea (who holds everything) both differ
// from Nil's hello. When Ana won the claim, her partial answer (one tombstone, three of ten notes) moved Nil's summary,
// and Nil took that as "a catch-up is still arriving" and never asked Bea's better offer: the run (or the notes Ana
// lacked) reached Nil only with the next hello, 10-12 minutes later. Nil now skips that second ask only while records
// of that type are still arriving (the last one less than S.QUIET seconds ago), so a long catch-up in slices is still
// not started twice (tests/sync_catchup_slices.net.mjs). Seeds 5 and 7 are the ones where Ana wins the claim.
import { Net } from '../tools/lua-net.mjs';

// kind "qd": Bea holds a live run and a cancelled one, Ana only the cancelled one's tombstone.
// kind "gn": Bea holds ten guild notes, Ana three of them.
function scenario(kind, seed) {
  const names = ['Ana', 'Bea', 'Nil'];
  const net = new Net(names);
  net.leave('Bea');
  names.forEach((n, ci) => net.run(n, `local _, ns = ...
STUB.memberInfo = { Ana = { presence = 1 }, Bea = { presence = 1 }, Nil = { presence = 1 } }
STUB.guildMembers.Dora = true
for i = 1, 10 do STUB.guildMembers["Mate" .. i] = true end
ns.Roster.InvalidateGuildRoster()
math.randomseed(${seed} * 10 + ${ci})
local now = GetServerTime()
if "${kind}" == "qd" then
  local qd = ns.Sync.Store("qd")
  if "${n}" ~= "Nil" then qd["dead0001"] = { t = "qd", id = "dead0001", o = "Dora", v = now - 100, e = now + 86400, dead = true } end
  if "${n}" == "Bea" then qd["c0ffee01"] = { t = "qd", id = "c0ffee01", o = "Dora", v = now - 3600, e = now + 86400, d = { d = 5, at = math.floor(now / 60) + 600 } } end
else
  local g = ns.Sync.Store("gn")
  local k = ("${n}" == "Bea") and 10 or (("${n}" == "Ana") and 3 or 0)
  for i = 1, k do local o = "Mate" .. i; local id = ns.NameKey(o); g[id] = { t = "gn", id = id, o = o, v = now - 1000 * i, e = now + 86400 * 100, d = { f = o, n = "note" } } end
end`));
  net.advance(5);
  net.join('Bea'); net.run('Bea', 'STUB.Advance(5)');
  const done = kind === 'qd'
    ? () => Number(net.run('Nil', 'local _, ns = ...; return ns.Sync.Get("qd", "c0ffee01") and 1 or 0')) === 1
    : () => Number(net.run('Nil', 'local _, ns = ...; local c = 0; for _ in pairs(ns.Sync.Store("gn")) do c = c + 1 end; return c')) === 10;
  net.run('Nil', 'local _, ns = ...; ns.Sync.Hello()');
  for (let s = 0; s < 120; s += 5) { net.advance(5); if (done()) return s + 5; }
  return null;
}

let bad = 0;
for (const [kind, seed] of [['qd', 5], ['qd', 7], ['gn', 5]]) {
  const t = scenario(kind, seed);
  console.log(`${kind} seed ${seed}: Nil complete after ${t === null ? 'more than 120' : t} s`);
  if (t === null || t > 60) { console.error(`FAIL: ${kind} seed ${seed}: the better copy was not asked`); bad++; }
}
if (bad) process.exit(1);
console.log('ok tests/sync_stale_peer_answer.net.mjs');
