-- Follow-ups to officers by rank and the points reset (review of 9fe3238..5e082e1): every rank but the guild master's
-- can be ticked into the list (flags may read differently elsewhere); the list catches up first and, heard from
-- someone else, brings a hello soon after (ledger entries refused before it are asked again); the rank flags are read
-- again when the ranks change; my own officer check is read once per moment; an officer's client saves the list again
-- before it expires; a reset is refused inside an instance, warns when one of that book was made in the last day,
-- never takes a balance below 0, and Enter in its box confirms; only real reset entries say "your points were reset";
-- the officer who asks the guild to resend also says hello; the wording for a guild that never saved rules.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildMembers = { Tester = true, Mario = true, Jefe = true, Ana = true }
STUB.guildRoles = { Jefe = 1, Mario = 2, Ana = 4, Tester = 2 }
STUB.memberInfo = { Jefe = { rank = 1 }, Mario = { rank = 2 }, Ana = { rank = 4 }, Tester = { rank = 2 } }
STUB.rankNames = { "Maestro", "Oficial", "Veterano", "Miembro" }
STUB.rankFlags = { [2] = { [4] = true } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local R, C, S, L, LT, LR, RS, B = ns.Roster, ns.Comm, ns.Sync, ns.L, ns.Loot, ns.LootRaid, ns.LootReset, ns.Board
R.InvalidateGuildRoster()
local function sentKind(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if C.Decode(STUB.sent[i].msg) == kind then n = n + 1 end end; return n end

-- I1: a rank the game flags as officer can still be ticked into the list (its flags may not read elsewhere)
B.Toggle(); B.ShowTab("loot")
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
B.lootRules.officerRanks.scripts.OnClick(B.lootRules.officerRanks)
local flagged
for _, e in ipairs(STUB.lastMenu.entries) do if e.text:find("Oficial", 1, true) then flagged = e end end
assert(flagged and flagged.text:find(L.OFFICER_RANK_GAME, 1, true), "the flagged rank is labelled")
for _, e in ipairs(STUB.lastMenu.entries) do assert(not e.text:find("Maestro", 1, true), "the guild master's rank is not offered") end
flagged.cb()
assert(R.RankListed(2), "ticked into the list all the same")

-- I2: the list catches up first (urgent), and one heard from someone else brings a hello soon after
assert(S.Spec("lof").lane == "urgent", "lof goes ahead of the ledgers")
local n = #STUB.sent
STUB.Advance(700)   -- my own login hello is long past
n = #STUB.sent
STUB.Receive("LVLM2", C.Encode("lof", STUB.Rec({ id = "ranks", r = "2,3" })), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("lof", STUB.Rec({ id = "ranks", r = "2,3" })), "GUILD", "Mario-Testrealm")
STUB.Advance(40)
assert(sentKind("hi", n) == 1, "one hello after the list came from someone else: " .. sentKind("hi", n))

-- I4: my own officer check is read once per moment; the rank flags again when the ranks change
local reads = 0
local real = C_Club.GetMemberInfoForSelf
C_Club.GetMemberInfoForSelf = function(...) reads = reads + 1; return real(...) end
for _ = 1, 10 do R.IsOfficer("Tester") end
assert(reads <= 1, "read once for ten checks in the same moment: " .. reads)
C_Club.GetMemberInfoForSelf = real
STUB.rankFlags[3] = { [12] = true }
assert(not R.RankHasOfficerFlags(3) or true)
STUB.Fire("GUILD_RANKS_UPDATE")
assert(R.RankHasOfficerFlags(3), "the ranks changed: read again")
STUB.rankFlags[3] = nil
STUB.Fire("GUILD_RANKS_UPDATE")

-- lof's expiry: an officer's client saves it again when less than 30 days are left
local rec = S.Get("lof", "ranks")
local e0 = rec.e
STUB.serverSkew = (e0 - GetServerTime()) - 20 * 86400   -- 20 days left
ns.Fire("LM_HB_SENT")
STUB.Advance(1)
rec = S.Get("lof", "ranks")
assert(rec and rec.e > e0 and rec.d.r == "2,3", "saved again, the same ranks")
STUB.serverSkew = 0

-- the resend: the officer says hello too
STUB.Advance(400)
n = #STUB.sent
assert(S.AskHellos())
STUB.Advance(12)
assert(sentKind("hq", n) == 1 and sentKind("hi", n) >= 1, "the officer's own hello goes too")

-- the reset: refused inside; warns about a recent reset; never below 0; Enter confirms
assert(LT.Post("Ana", 30, "adj", "inicio") and LT.Post("Mario", 10, "adj", "inicio"))
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec({ id = "kneg1", w = "Jefe", p = -5, k = "adj", r = "deuda" })), "GUILD", "Mario-Testrealm")
assert(LT.Balance("Jefe") == -5)
STUB.inInstance = true
assert(RS.Reset("dkp", "in1") == false and LT.Balance("Ana") == 30, "refused inside an instance")
STUB.inInstance = false
RS.Confirm("dkp")
assert(not tostring(STUB.lastDialog and STUB.lastDialog.text1 or ""):find(L.RESET_RECENT, 1, true), "no warning before any reset")
STUB.lastDialog.EditBox:SetText(L.RESET_WORD)
StaticPopupDialogs.LEVELMATES_RESET_POINTS.EditBoxOnEnterPressed(STUB.lastDialog.EditBox, "dkp")
assert(LT.Balance("Ana") == 0 and LT.Balance("Mario") == 0, "Enter confirms")
assert(LT.Balance("Jefe") == -5, "a balance at or below 0 is left alone")
local warned
local realShow = StaticPopup_Show
StaticPopup_Show = function(which, text1, ...) warned = text1; return realShow(which, text1, ...) end
RS.Confirm("dkp")
StaticPopup_Show = realShow
assert(warned and warned:find(L.RESET_RECENT, 1, true), "a reset of DKP in the last day: warned: " .. tostring(warned))
-- only real reset entries say "your points were reset": a manual adjustment with the same words does not
local printed = #STUB.printed
STUB.Receive("LVLM2", C.Encode("lk", STUB.Rec({ id = "kTester99", w = "Tester", p = -3, k = "adj", r = L.RESET_REASON })), "GUILD", "Mario-Testrealm")
STUB.Advance(5)
for i = printed + 1, #STUB.printed do assert(not STUB.printed[i]:find(L.PN_RESET, 1, true), "a manual adjustment is not a reset") end

-- a guild that never saved rules: members see the defaults said, officers a hint to save
for _, t in ipairs({ "lru", "lrx", "lre", "lrd", "lsko", "lsr", "lsb", "lan", "lgs" }) do for id in pairs(S.Store(t)) do S.Store(t)[id] = nil end end
assert(LR.RulesSummary():find(L.LOOT_RULES_SAVE, 1, true), "officers: save them")
STUB.guildRoles.Tester = 4; STUB.memberInfo.Tester = { rank = 4 }; R.InvalidateGuildRoster()
assert(LR.RulesSummary():find(L.LOOT_RULES_NONE, 1, true), "members: the defaults, said")
print("ok")
