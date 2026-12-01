-- Dying to a player: the death recap (a fake C_DeathRecap here) names the player closest to the death within 20 s;
-- a question is offered (LM_WAR_KILLED_BY), never in battlegrounds or arenas, never for an empty, hidden or repeated
-- recap; a killer already on the guild's list counts one more death at once and says so
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, WD, C, L = ns.War, ns.WarDeath, ns.Comm, ns.L
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local asked = {}
ns.On("LM_WAR_KILLED_BY", function(k) asked[#asked + 1] = k end)
local function die(events)
	if events then STUB.recaps[#STUB.recaps + 1] = { id = #STUB.recaps + 1, events = events } end
	STUB.Fire("PLAYER_DEAD"); STUB.Advance(1)
end
local function hit(name, guid, t) return { sourceName = name, sourceGUID = guid, timestamp = t } end

-- the player closest to the death, within its last 20 seconds
die({ hit("Lobo", "Creature-0-1", 1000), hit("Malo Feo", "Player-1-A", 1010), hit("Otro", "Player-1-B", 985), hit("Lobo", "Creature-0-1", 1012) })
assert(#asked == 1 and asked[1].n == "Malo Feo" and WD.Last() == "Malo Feo", "asked about the killer")
assert(WD.KillerOf({ hit("Otro", "Player-1-B", 950), hit("Lobo", "Creature-0-1", 1000) }) == nil, "more than 20 s before the death: no killer")
assert(WD.KillerOf({}) == nil and WD.KillerOf({ hit("Malo-" .. GetRealmName(), "Player-1-A", 5) }).n == "Malo", "empty; my realm cut")
-- the same recap again (a death that left none), an empty one, one with no player: no question
die(); die({}); die({ hit("Lobo", "Creature-0-1", 2000) })
assert(#asked == 1, "no killer, no question")
-- hidden values and failing calls: no question, no error
issecretvalue = function(v) return v == "Secreto" end
die({ hit("Secreto", "Player-1-S", 3000) })
local SECRET = {}
issecretvalue = function(v) return v == SECRET end
local realIds, realEvents = C_DeathRecap.GetRecapIDs, C_DeathRecap.GetRecapEvents
C_DeathRecap.GetRecapIDs = function() return SECRET end
die({ hit("Rival", "Player-1-R", 3100) })
C_DeathRecap.GetRecapIDs = realIds
C_DeathRecap.GetRecapEvents = function() error("hidden") end
die({ hit("Rival", "Player-1-R", 3200) })
C_DeathRecap.GetRecapEvents = realEvents
issecretvalue = nil
assert(#asked == 1 and #STUB.handled == 0, "hidden or failing: nothing, and no error")
-- battlegrounds and arenas: never
STUB.inInstance, STUB.instanceType = true, "pvp"
die({ hit("Rival", "Player-1-R", 4000) })
STUB.instanceType = "arena"
die({ hit("Rival", "Player-1-R", 4100) })
STUB.inInstance, STUB.instanceType = nil, nil
assert(#asked == 1, "never in battlegrounds or arenas")
-- a guildmate (a duel gone wrong): no question
die({ hit("Mario", "Player-1-M", 5000) })
assert(#asked == 1, "a guildmate is no enemy")
-- the question off: none, the killer still remembered
ns.db.settings.warAsk = false
die({ hit("Pesado", "Player-1-P", 6000) })
assert(#asked == 1 and WD.Last() == "Pesado", "the option off: no question, the last killer kept")
ns.db.settings.warAsk = true
-- my target is the killer: its class and guild come along
STUB.units.target = { name = "Nuevo", player = true, classFile = "MAGE", guild = "Los Rojos" }
die({ hit("Nuevo", "Player-1-N", 7000) })
assert(asked[2] and asked[2].n == "Nuevo" and asked[2].c == "MAGE" and asked[2].g == "Los Rojos", "class and guild from the target")
STUB.units.target = nil
-- already on the guild's list: one more death on my own record, said in chat, no question
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Malo Feo", k = 3, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
local p = #STUB.printed
die({ hit("Malo Feo", "Player-1-A", 8000) })
local f = last("wk")
assert(#asked == 2 and f.id == War.KillerId("Malo Feo", "Tester") and f.k == 1, "my own record of it, no question")
assert(said(p, string.format(L.WAR_DEATH_AGAIN, "Malo Feo", 4)), "said in chat")
die({ hit("Malo Feo", "Player-1-A", 9000) })
assert(last("wk").k == 2 and War.Find("Malo Feo").killer.k == 5, "and again")
-- the client may list the recaps newest first: the newest (largest id) is read, and a second death is not skipped
STUB.recaps = { { id = 105, events = { hit("Primero Uno", "Player-1-P1", 10000) } } }
die()
assert(asked[3] and asked[3].n == "Primero Uno", "the first death")
STUB.recaps = { { id = 107, events = { hit("Segundo Dos", "Player-1-S2", 11000) } }, { id = 105, events = { hit("Primero Uno", "Player-1-P1", 10000) } } }
die()
assert(asked[4] and asked[4].n == "Segundo Dos", "newest first: the newest read, the second death not skipped")
-- no death recap in the client, or an empty one: said once in the debug log
ns.db.settings.debug = true
local p0 = #STUB.printed
local realRecap = C_DeathRecap
C_DeathRecap = nil
die(); die()
C_DeathRecap = realRecap
local logged = 0
for i = p0 + 1, #STUB.printed do if STUB.printed[i]:find("death recap", 1, true) then logged = logged + 1 end end
assert(logged == 1, "no recap API: logged once, got " .. logged)
ns.db.settings.debug = false
-- "My deaths on the wall" off: a killer already on the guild's list counts no more for the guild (nothing sent); a chat
-- line here, and my own list counts it when they are on it
ns.db.settings.shareDeaths = false
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Callado Uno", "Mario"), n = "Callado Uno", k = 2, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
War.AddPersonal("Callado Uno")
local sent0, p1 = #STUB.sent, #STUB.printed
STUB.recaps = { { id = 200, events = { hit("Callado Uno", "Player-1-C1", 12000) } } }
die()
local wkSent = false
for i = sent0 + 1, #STUB.sent do if (C.Decode(STUB.sent[i].msg)) == "wk" then wkSent = true end end
assert(not wkSent and War.Find("Callado Uno").killer.k == 2, "nothing to the guild")
assert(War.Find("Callado Uno").personal.k == 2, "my own list counts it")
assert(said(p1, string.format(L.WAR_DEATH_AGAIN_MINE, "Callado Uno")) and #asked == 4, "a chat line here, no question")
ns.db.settings.shareDeaths = true
STUB.recaps = { { id = 201, events = { hit("Callado Uno", "Player-1-C1", 13000) } } }
die()
assert(War.Find("Callado Uno").killer.k == 3, "on: one more for the guild")
-- names by the lists' rule: a guildmate's first name is a guildmate; my target with only its first name in the recap
STUB.guildMembers["Pepa Lopez"] = true; ns.Roster.InvalidateGuildRoster()
STUB.recaps = { { id = 202, events = { hit("Pepa", "Player-1-PL", 14000) } } }
die()
assert(#asked == 4, "a guildmate by her first name: no question")
STUB.units.target = { name = "Nuevo", surname = "Rival", player = true, classFile = "PRIEST", guild = "Los Verdes" }
STUB.recaps = { { id = 203, events = { hit("Nuevo", "Player-1-NR", 15000) } } }
die()
STUB.units.target = nil
assert(asked[5] and asked[5].n == "Nuevo Rival" and asked[5].c == "PRIEST" and asked[5].g == "Los Verdes", "my target by first name: full name, class, guild")
