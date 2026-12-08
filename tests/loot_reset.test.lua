-- An officer resets points to zero (0.12.1, asked by the user): Rules page, "Reset points...", the book (EPGP, DKP or
-- both), then a confirmation where the officer types the locale's word (BORRAR / DELETE); anything else cancels. It
-- writes ordinary adjustment entries (no new values in released records, so 0.12.0 clients replay the same): DKP,
-- minus each non-zero balance; EPGP, minus each EP and GP rounded up (the replay floors each at 0, so decimals from a
-- decay end at exactly 0). Operation ids from the reset's id: a retry writes nothing twice. The history stays; my own
-- notice says "your points were reset", not "-140 EP".
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 2, Mario = 2, Ana = 4, Luis = 4 }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LT, EP, RS, C, R, L, S = ns.Loot, ns.Epgp, ns.LootReset, ns.Comm, ns.Roster, ns.L, ns.Sync
R.InvalidateGuildRoster()
-- DKP balances and EPGP standings, with decimals after two decays
assert(LT.Post("Ana", 50, "adj", "inicio") and LT.Post("Luis", 20, "adj", "inicio") and LT.Post("Tester", 10, "adj", "inicio"))
assert(LT.Post("Ana", -15, "spend", "Casco"))
assert(EP.Post("Ana", 100, 30, "ep", "Lucifron") and EP.Post("Luis", 0, 7, "gp", "Botas") and EP.Post("Tester", 40, 0, "ep", "Lucifron"))
STUB.Advance(5)
for i = 1, 2 do STUB.Receive("LVLM2", C.Encode("le", STUB.Rec({ k = "decay", x = 10, at = GetServerTime() - 1 + i, r = "decay" })), "GUILD", "Mario-Testrealm") end
STUB.Advance(5)
local ep, gp = EP.Of("Ana")
assert(ep > 80 and ep < 82 and gp > 24 and gp < 25 and gp ~= math.floor(gp), "decimals after the decays: " .. ep .. " / " .. gp)
local lk0, le0 = #S.List("lk"), #S.List("le")

-- a member cannot
STUB.guildRoles.Tester = 4; R.InvalidateGuildRoster()
assert(not RS.Reset("both", "x1"), "a member cannot reset")
assert(#S.List("lk") == lk0 and #S.List("le") == le0, "nothing written")
STUB.guildRoles.Tester = 2; R.InvalidateGuildRoster()

-- the Rules page: the button, the book, the word; anything else cancels
local B = ns.Board
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.resetPoints and P.resetPoints:IsShown(), "officers see the button")
P.resetPoints.scripts.OnClick(P.resetPoints)
STUB.MenuEntry(L.RESET_BOOK_both).cb()
assert(STUB.lastPopup == "LEVELMATES_RESET_POINTS", "a confirmation with a box")
STUB.lastDialog.EditBox:SetText("borrar no")
STUB.PressPopup(1)
assert(LT.Balance("Ana") == 35 and #S.List("lk") == lk0, "a wrong word: cancelled")
P.resetPoints.scripts.OnClick(P.resetPoints)
STUB.MenuEntry(L.RESET_BOOK_both).cb()
STUB.lastDialog.EditBox:SetText(L.RESET_WORD:lower())
local printed = #STUB.printed
STUB.PressPopup(1)
STUB.Advance(2)

-- everyone at 0 in both books; the history stays
for _, n in ipairs({ "Ana", "Luis", "Tester" }) do
	local e, g = EP.Of(n)
	assert(LT.Balance(n) == 0 and e == 0 and g == 0, n .. " at 0: " .. LT.Balance(n) .. " " .. e .. " " .. g)
end
assert(#S.List("lk") == lk0 + 3 and #S.List("le") == le0 + 3, "three entries in each book, appended: " .. #S.List("lk") .. " " .. #S.List("le"))
for _, e in ipairs(LT.Standings()) do assert(e.total == 0, "standings at 0") end
local said = false
for i = printed + 1, #STUB.printed do
	local line = STUB.printed[i]
	if line:find(string.format(L.RESET_DONE, 3), 1, true) then said = true end
	assert(not line:find("-10 DKP", 1, true) and not line:find("-40 EP", 1, true), "my notice is not a minus line: " .. line)
end
assert(said, "the officer is told how many were reset")
local mine = 0
for i = printed + 1, #STUB.printed do if STUB.printed[i]:find(L.PN_RESET, 1, true) then mine = mine + 1 end end
assert(mine == 1, "one line: your points were reset (" .. mine .. ")")

-- a retry of the same reset writes nothing; a new reset with nothing left writes nothing either
local lk1, le1 = #S.List("lk"), #S.List("le")
assert(LT.Post("Ana", 5, "adj", "otra vez"))
local id = LT.OperationId("reset:r1:dkp", "Ana")
RS.Reset("dkp", "r1")
assert(LT.Balance("Ana") == 0, "a new reset")
local count = #S.List("lk")
RS.Reset("dkp", "r1")
assert(#S.List("lk") == count and S.Get("lk", id), "the same reset again: nothing twice")
RS.Reset("both", "r2")
assert(#S.List("lk") == count and #S.List("le") == le1, "nothing left to reset: nothing written")
print("ok")
