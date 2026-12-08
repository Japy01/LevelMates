-- Officers by rank permissions, the same rule for writers and receivers (fix from a real report: an officer whose rank
-- the community maps to "member" wrote EPGP entries and rules that every other client refused). A guildmate is an
-- officer when they are the guild master, have the community's officer role, their rank has officer permissions (the
-- game's rank flags: speak in officer chat or edit officer notes), or their rank is in the guild's list of ranks
-- that count as officers in the addon (lof). The list is edited by officers (anyone the rule already recognises), its
-- author and date shown; the guild master always counts and the list cannot leave nobody but the guild master able to
-- edit it. A client that cannot read the flags falls back to the role rule and the list: never a right by mistake.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildMembers = { Tester = true, Mario = true, Jefe = true, Ana = true }
STUB.guildRoles = { Jefe = 1, Mario = 4, Ana = 4, Tester = 4 }
STUB.memberInfo = { Jefe = { rank = 1 }, Mario = { rank = 3 }, Ana = { rank = 5 }, Tester = { rank = 3 } }
STUB.rankNames = { "Maestro", "Oficial", "Veterano", "Miembro", "Recluta" }
STUB.rankFlags = { [1] = { [4] = true, [12] = true }, [2] = { [4] = true, [12] = true } }   -- readable: rank 3 (Veterano) has none
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local R, C, S, L, EP, LR = ns.Roster, ns.Comm, ns.Sync, ns.L, ns.Epgp, ns.LootRaid
R.InvalidateGuildRoster()
local function lre(on) return C.Encode("lre", STUB.Rec({ id = "rules", on = on })) end

-- Mario (role "member", rank Veterano without officer flags): not an officer; his rules are refused
assert(not R.IsOfficer("Mario"), "no officer flags, not listed: not an officer")
STUB.Receive("LVLM2", lre(1), "GUILD", "Mario-Testrealm")
assert(not EP.Rules().on, "his EPGP switch refused")
-- his rank gets officer permissions: now he is, and his records are taken
STUB.rankFlags[3] = { [4] = true }
R.InvalidateGuildRoster()
assert(R.IsOfficer("Mario"), "officer chat permission: an officer")
STUB.Receive("LVLM2", lre(1), "GUILD", "Mario-Testrealm")
assert(EP.Rules().on, "his EPGP switch taken")
STUB.Receive("LVLM2", C.Encode("le", STUB.Rec({ w = "Ana", k = "ep", ep = 10, r = "Lucifron" })), "GUILD", "Mario-Testrealm")
assert(EP.Of("Ana") == 10, "his EP entry taken")
-- I have the same rank: my own check agrees, whatever the game's officer flag says
assert(R.IAmOfficer() and R.IsOfficer("Tester"), "I am one too, by the same rule")
STUB.rankFlags[3] = nil
R.InvalidateGuildRoster()
STUB.iAmOfficer = true   -- the game's own flag says officer, but the guild's rule does not: not for the addon
assert(not R.IAmOfficer() and not R.IsOfficer("Tester"), "writer and receivers agree: not an officer")
STUB.iAmOfficer = false

-- a client that cannot read the flags: the role rule and the list only
C_GuildInfo.GuildControlGetRankFlags = nil
STUB.rankFlags[3] = { [4] = true }
R.InvalidateGuildRoster()
assert(not R.IsOfficer("Mario"), "unreadable flags grant nothing")
assert(R.IsOfficer("Jefe"), "the guild master always")
-- the list: the guild master puts Veterano in it; then Mario counts
STUB.Receive("LVLM2", C.Encode("lof", STUB.Rec({ id = "ranks", r = "3" })), "GUILD", "Jefe-Testrealm")
assert(R.IsOfficer("Mario") and R.IAmOfficer(), "a listed rank counts")
local text = R.OfficersText()
assert(text:find("Maestro", 1, true) and text:find("Veterano", 1, true) and not text:find("Miembro", 1, true), "who counts, in words: " .. text)
assert(R.OfficersChangedText():find("Jefe", 1, true), "who changed it: " .. R.OfficersChangedText())
-- a member's list is refused
STUB.Receive("LVLM2", C.Encode("lof", STUB.Rec({ id = "ranks", r = "3,5" })), "GUILD", "Ana-Testrealm")
assert(not R.IsOfficer("Ana"), "a member cannot change the list")
-- an officer (me, listed) can change it: add Recluta
assert(R.SetOfficerRanks({ 3, 5 }), "an officer edits the list")
assert(R.IsOfficer("Ana"), "Recluta counts now")
-- the guild master is never in question: a list without rank 1 still counts them
assert(R.SetOfficerRanks({ 3 }), "Recluta out again")
assert(R.IsOfficer("Jefe") and not R.IsOfficer("Ana"), "the guild master always counts")
-- the list cannot leave nobody but the guild master able to edit it
assert(R.SetOfficerRanks({}) == false, "refused: nobody but the guild master would be an officer")
assert(R.IsOfficer("Mario"), "unchanged")
-- a member cannot edit it
STUB.memberInfo.Tester = { rank = 4 }
R.InvalidateGuildRoster()
assert(not R.IAmOfficer() and R.SetOfficerRanks({ 3, 4 }) == false, "a member cannot edit")
-- the summary says who counts
STUB.memberInfo.Tester = { rank = 3 }
R.InvalidateGuildRoster()
assert(LR.RulesSummary():find(string.format(L.LOOT_RULE_OFFICERS, R.OfficersText()), 1, true), "the rules summary names the ranks")
print("ok")
