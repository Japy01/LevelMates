-- The war list's switches: on the Notices page under their own header, with the shipped defaults; quiet mode turns off
-- guildmates' sightings on screen and keeps my own war notices; the skull switch takes the marks off at once
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local S, L, st = ns.Settings, ns.L, ns.db.settings
local KEYS = { warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true }
local notices
for _, page in ipairs(S.pages) do if page.name == L.OPT_PAGE_NOTICES then notices = page end end
local header = false
for _, i in ipairs(notices.layout and notices.layout.inits or {}) do if i.header == L.OPT_NOTICE_WAR then header = true end end
assert(header, "a War list header on Notices")
local onPage = 0
for _, s in ipairs(notices.settings) do if KEYS[s.key] ~= nil then onPage = onPage + 1; assert(s.default == KEYS[s.key] and s.checkbox, s.key .. ": a checkbox with its default") end end
assert(onPage == 6, "the six switches on Notices: " .. onPage)
st.warSightScreen = true
S.SetQuiet(true)
assert(st.warSightScreen == false and st.warSkull and st.warScreen and st.warSound and st.warChat and st.warAsk, "quiet: guildmates' sightings off, my own war notices stay")
S.SetQuiet(false)
assert(st.warSightScreen == true, "and back")
-- the skull switch: the shown marks follow at once
ns.War.AddKiller("Malo Feo")
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local plate = C_NamePlate.GetNamePlateForUnit("nameplate1")
assert(plate.lmWar:IsShown(), "marked")
S.byKey.warSkull:SetValue(false)
assert(not plate.lmWar:IsShown(), "the switch takes it off")
S.byKey.warSkull:SetValue(true)
assert(plate.lmWar:IsShown(), "and puts it back")
