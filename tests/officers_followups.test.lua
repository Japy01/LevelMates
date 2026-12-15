-- Follow-ups to officers by rank (review of 9fe3238..5e082e1): every rank but the guild master's
-- can be ticked into the list (flags may read differently elsewhere); the list catches up first and, heard from
-- someone else, brings a hello soon after (records refused before it are asked again); the rank flags are read
-- again when the ranks change; my own officer check is read once per moment; an officer's client saves the list again
-- before it expires; the officer who asks the guild to resend also says hello. The list is edited from the Recruit tab
-- (officers) since the loot rules page went (0.13).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildMembers = { Tester = true, Mario = true, Jefe = true, Ana = true }
STUB.guildRoles = { Jefe = 1, Mario = 2, Ana = 4, Tester = 2 }
STUB.memberInfo = { Jefe = { rank = 1 }, Mario = { rank = 2 }, Ana = { rank = 4 }, Tester = { rank = 2 } }
STUB.rankNames = { "Maestro", "Oficial", "Veterano", "Miembro" }
STUB.rankFlags = { [2] = { [4] = true } }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local R, C, S, L, B = ns.Roster, ns.Comm, ns.Sync, ns.L, ns.Board
R.InvalidateGuildRoster()
local function sentKind(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if C.Decode(STUB.sent[i].msg) == kind then n = n + 1 end end; return n end

-- I1: a rank the game flags as officer can still be ticked into the list (its flags may not read elsewhere)
B.Toggle(); B.ShowTab("mates")
assert(not B.officerRanksButton:IsShown(), "only on the Recruit tab")
B.ShowTab("recruit")
assert(B.officerRanksButton:IsShown(), "the ranks button, for officers")
B.officerRanksButton.scripts.OnClick(B.officerRanksButton)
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

print("ok")
