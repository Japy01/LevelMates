-- Someone from the war list near me: a skull (crossed swords for a guild at war) on the nameplate, a notice on screen,
-- the raid warning and a chat line with the note, once per enemy every 5 minutes; nothing for guildmates, NPCs or
-- hidden names; a protected nameplate keeps the notice; each part has its switch; marks follow list changes
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, WW, C, L = ns.War, ns.WarWatch, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
War.AddKiller("Malo Feo", { nt = "campea el cruce" })
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos", nt = "nos atacan" }), "GUILD", "Luis-Testrealm")
War.AddPersonal("Pesado")
STUB.Advance(1)

-- a killer's nameplate: everything, once
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true, classFile = "ROGUE" }
local sounds, printed, screen = #STUB.sounds, #STUB.printed, #UIErrorsFrame.messages
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local plate = C_NamePlate.GetNamePlateForUnit("nameplate1")
assert(plate.lmWar and plate.lmWar:IsShown() and plate.lmWar.texture == WW.SKULL, "the skull")
assert(#STUB.sounds == sounds + 1 and STUB.sounds[#STUB.sounds] == SOUNDKIT.RAID_WARNING, "the raid warning")
local text = string.format(L.WAR_ALERT_KILLER, "Malo Feo", 1, "Tester")
assert(#UIErrorsFrame.messages == screen + 1 and UIErrorsFrame.messages[#UIErrorsFrame.messages] == text, "on screen")
assert(said(printed, text .. " — campea el cruce"), "the chat line with the note")
assert(War.LastSeen("Malo Feo") == time(), "last seen")
-- within 5 minutes (target, mouse-over, the plate again): nothing new
sounds = #STUB.sounds
STUB.units.target = STUB.units.nameplate1; STUB.Fire("PLAYER_TARGET_CHANGED")
STUB.units.mouseover = STUB.units.nameplate1; STUB.Fire("UPDATE_MOUSEOVER_UNIT")
STUB.Advance(200); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#STUB.sounds == sounds, "once in 5 minutes")
-- unseen 5 minutes: again
STUB.Advance(301); STUB.Fire("PLAYER_TARGET_CHANGED")
assert(#STUB.sounds == sounds + 1, "back after 5 minutes unseen")

-- a guild at war's member, not listed: crossed swords and its note
STUB.units.nameplate2 = { name = "Rojo", surname = "Cualquiera", player = true, guild = "Los Rojos" }
printed = #STUB.printed
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
local p2 = C_NamePlate.GetNamePlateForUnit("nameplate2")
assert(p2.lmWar:IsShown() and p2.lmWar.texture == WW.SWORDS, "the swords")
assert(said(printed, string.format(L.WAR_ALERT_GUILD, "Rojo Cualquiera", "Los Rojos") .. " — nos atacan"), "a guild at war's notice")
-- the plate goes: the mark too; a recycled plate for someone else: no mark
STUB.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
assert(not p2.lmWar:IsShown(), "mark gone with the plate")
STUB.units.nameplate2 = { name = "Neutral", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
assert(not p2.lmWar:IsShown(), "a recycled plate loses the mark")
-- my own list: the skull too
STUB.units.nameplate7 = { name = "Pesado", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
assert(C_NamePlate.GetNamePlateForUnit("nameplate7").lmWar:IsShown(), "my own list marks as well")

-- guildmates, NPCs with a listed name, hidden names, people off the lists: nothing, and their plates untouched
STUB.Advance(301)
sounds = #STUB.sounds
STUB.units.nameplate3 = { name = "Mario", player = true }
STUB.units.nameplate4 = { name = "Malo", surname = "Feo" }
STUB.units.nameplate6 = { name = "Nadie", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
issecretvalue = function(v) return v == "Secreto" end
STUB.units.nameplate5 = { name = "Secreto", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
issecretvalue = nil
assert(#STUB.sounds == sounds, "no notice for guildmates, NPCs, hidden names or strangers")
for _, u in ipairs({ "nameplate3", "nameplate4", "nameplate5", "nameplate6" }) do assert(not C_NamePlate.GetNamePlateForUnit(u).lmWar, "untouched: " .. u) end

-- a protected nameplate: no skull, the notice still
local real = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function() error("protected") end
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
C_NamePlate.GetNamePlateForUnit = real
assert(#STUB.sounds == sounds + 1, "the notice without the skull")

-- each part off
STUB.Advance(301)
local st = ns.db.settings
st.warSkull, st.warScreen, st.warSound, st.warChat = false, false, false, false
sounds, printed, screen = #STUB.sounds, #STUB.printed, #UIErrorsFrame.messages
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(not plate.lmWar:IsShown() and #UIErrorsFrame.messages == screen and #STUB.sounds == sounds and not said(printed, "Malo Feo"), "each part can be turned off")
st.warSkull, st.warScreen, st.warSound, st.warChat = true, true, true, true
-- the game's sound switch silences it too
STUB.Advance(301); st.sound = false; sounds = #STUB.sounds
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#STUB.sounds == sounds, "Sound off: no raid warning")
st.sound = true

-- the lists change while a plate is shown: its mark follows, with no notice
STUB.units.nameplate8 = { name = "Nuevo", surname = "Malo", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate8")
local p8 = C_NamePlate.GetNamePlateForUnit("nameplate8")
assert(not p8.lmWar, "not listed yet")
sounds = #STUB.sounds
War.AddKiller("Nuevo Malo")
STUB.Advance(1)
assert(p8.lmWar and p8.lmWar:IsShown() and #STUB.sounds == sounds, "marked once added, no notice")
War.RemoveKiller("Nuevo Malo")
STUB.Advance(1)
assert(not p8.lmWar:IsShown(), "unmarked once removed")
