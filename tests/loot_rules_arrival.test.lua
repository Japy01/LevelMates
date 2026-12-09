-- The rules' arrival, made visible (from the same report: six guildmates saw a plain DKP page and no points, silently).
-- A member without any of the guild's rules records sees "the rules have not arrived yet" on the Rules page and the
-- Standings; once they come, the page says whose they are and when. An officer's "Resend rules and points" asks every
-- guildmate online to say hello (hq, a new kind), so the summaries are compared and whoever lacks something gets it by
-- the usual catch-up; once every 5 minutes. The officer ranks list is edited from the Rules page (a menu of the
-- guild's ranks).
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.guildRoles = { Tester = 4, Mario = 2, Ana = 4 }
STUB.rankNames = { "Maestro", "Oficial", "Veterano", "Miembro", "Recluta" }
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LR, R, C, S, L, B = ns.LootRaid, ns.Roster, ns.Comm, ns.Sync, ns.L, ns.Board
R.InvalidateGuildRoster()
local function sentKind(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if C.Decode(STUB.sent[i].msg) == kind then n = n + 1 end end; return n end

-- no rules yet: said on the Rules page and the Standings
assert(not LR.HasRules(), "nothing from the guild yet")
assert(LR.RulesSummary():find(L.LOOT_RULES_NONE, 1, true), "the summary says so")
B.Toggle(); B.ShowTab("loot")
B.lootView = "standings"; B.Refresh()
assert(B.subtitle.text == L.LOOT_RULES_NONE, "the Standings say so: " .. tostring(B.subtitle.text))
-- Mario's rules arrive: whose and when
local f = STUB.Rec({ id = "rules", bp = 10, ap = 5, md = "dkp" })
STUB.Receive("LVLM2", C.Encode("lru", f), "GUILD", "Mario-Testrealm")
assert(LR.HasRules(), "they came")
local text = LR.RulesSummary()
assert(not text:find(L.LOOT_RULES_NONE, 1, true) and text:find(string.format(L.LOOT_RULES_BY, "Mario", date("%d/%m/%Y", f.v)), 1, true), "whose and when: " .. text)
B.Refresh()
assert(B.subtitle.text ~= L.LOOT_RULES_NONE, "the Standings as usual")
-- and the Standings say whose rules, which mode and when (members could not tell whether the rules had arrived)
assert(B.subtitle.text == string.format(L.SUB_LOOT_WITH_RULES, "Mario", L.LC_MODE_dkp, date("%d/%m/%Y", f.v)), "whose, mode, when: " .. tostring(B.subtitle.text))

-- a guildmate hears an officer's hq: says hello within seconds, once in five minutes; a member's hq is ignored
local n = #STUB.sent
STUB.Receive("LVLM2", C.Encode("hq", {}), "GUILD", "Ana-Testrealm")
STUB.Advance(12)
assert(sentKind("hi", n) == 0, "a member's request: nothing")
STUB.Receive("LVLM2", C.Encode("hq", {}), "GUILD", "Mario-Testrealm")
STUB.Advance(12)
assert(sentKind("hi", n) >= 1, "an officer's: my hello")
local hellos = sentKind("hi", n)
STUB.Receive("LVLM2", C.Encode("hq", {}), "GUILD", "Mario-Testrealm")
STUB.Advance(12)
assert(sentKind("hi", n) == hellos, "not again within five minutes")

-- the officer's button: shown to officers, once every 5 minutes
STUB.guildRoles.Tester = 2; R.InvalidateGuildRoster()
B.lootRulesButton.scripts.OnClick(B.lootRulesButton)
local P = B.lootRules
assert(P.resend and P.resend:IsShown(), "the button, for officers")
n = #STUB.sent
P.resend.scripts.OnClick(P.resend)
STUB.Advance(1)
assert(sentKind("hq", n) == 1, "the request went")
P.resend.scripts.OnClick(P.resend)
STUB.Advance(1)
assert(sentKind("hq", n) == 1, "not twice in five minutes")
STUB.Advance(300)
P.resend.scripts.OnClick(P.resend)
STUB.Advance(1)
assert(sentKind("hq", n) == 2, "again after five minutes")

-- the officer ranks: a menu of the guild's ranks; a click adds or takes out a rank
assert(P.officerRanks and P.officerRanks:IsShown(), "the ranks button, for officers")
P.officerRanks.scripts.OnClick(P.officerRanks)
local entry
for _, e in ipairs(STUB.lastMenu.entries) do if e.text:find("Veterano", 1, true) then entry = e end end
assert(entry, "the guild's ranks are listed")
entry.cb()
local ranks = R.OfficerRanks()
assert(#ranks == 1 and ranks[1] == 3, "Veterano counts now")
STUB.guildRoles.Tester = 4; R.InvalidateGuildRoster(); B.Refresh()
assert(not P.resend:IsShown() and not P.officerRanks:IsShown(), "members: neither button")

print("ok")
