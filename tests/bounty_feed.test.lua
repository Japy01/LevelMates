-- The guild wall knows two more kinds: a bounty posted (bty) and a head claimed (bhd), from guildmates too; older
-- versions drop them (spec 2026-12-01-levelmates-war-list-design, Datos: Muro)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local F, C, L = ns.Feed, ns.Comm, ns.L
for _, k in ipairs({ "bty", "bhd" }) do
	STUB.Receive("LVLM2", C.Encode("fe", STUB.Rec{ k = k, a = 0, b = "Malo Feo", t = F.Now() }), "GUILD", "Mario-Testrealm")
end
local texts = {}
for _, e in ipairs(F.List()) do texts[e.k] = F.Text(e) end
assert(texts.bty == string.format(L.FEED_BTY, "Malo Feo"), "a bounty on the wall: " .. tostring(texts.bty))
assert(texts.bhd == string.format(L.FEED_BHD, "Malo Feo"), "a head on the wall: " .. tostring(texts.bhd))
F.Share("bhd", 0, "Otro Malo")
local mine = false
STUB.Advance(5)
for _, m in ipairs(STUB.sent) do local kind, f = C.Decode(m.msg); if kind == "fe" and f.k == "bhd" and f.b == "Otro Malo" then mine = true end end
assert(mine, "mine goes out")
