-- "Show wanted posters": on the Notices page under War list, on by default; quiet mode turns it off and back
-- (spec 2026-12-01-levelmates-war-list-design, Piezas: Settings)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local S, L, st = ns.Settings, ns.L, ns.db.settings
assert(ns.DEFAULTS.warPoster == true and st.warPoster == true, "on by default")
local notices
for _, page in ipairs(S.pages) do if page.name == L.OPT_PAGE_NOTICES then notices = page end end
local switch
for _, s in ipairs(notices.settings) do if s.key == "warPoster" then switch = s end end
assert(switch and switch.checkbox and switch.default == true and switch.name == L.OPT_WAR_POSTER, "a checkbox on Notices")
S.SetQuiet(true)
assert(st.warPoster == false and st.warSkull, "quiet: no posters popping up")
S.SetQuiet(false)
assert(st.warPoster == true, "and back")
