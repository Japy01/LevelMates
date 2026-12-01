-- The bounty form (officers): from "Post bounty" (empty) or a killer's / guild's row (the target written in); gold,
-- DKP, once or each head with its daily cap, when it ends and a note; Post sends it (the poster opens), a refusal
-- keeps the form (spec 2026-12-01-levelmates-war-list-design, decision 6)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, BT, BV, WV, War, L = ns.Board, ns.Bounty, ns.BountyView, ns.WarView, ns.War, ns.L
local function row(name) for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry and r.name.text == name then return r end end end
War.AddKiller("Malo Feo", { c = "ROGUE" })
B.Toggle(); B.ShowTab("war")
-- a member: no form
BV.AskPost({ t = "p", n = "Malo Feo" })
assert(not _G.LevelMatesBountyForm, "a member gets no form")
STUB.iAmOfficer = true
-- from the killer's row: the target written in
local r = row("Malo Feo")
r.button.scripts.OnClick(r.button, "LeftButton")
STUB.MenuEntry(L.BTY_MENU_POST).cb()
local f = _G.LevelMatesBountyForm
assert(f and f:IsShown() and f.name:GetText() == "Malo Feo" and f.kind.text == L.BTY_KIND_PLAYER and f.repeats.text == L.BTY_RP_ONCE and f.expiry.text == L.BTY_EX_1W and not f.cap:IsShown() and not f.cap.label:IsShown(), "the form, its defaults")
-- each head shows the cap; the expiry picker offers 1 day to 4 weeks and no date
f.repeats.scripts.OnClick(f.repeats)
STUB.MenuEntry(L.BTY_RP_EACH).cb()
assert(f.cap:IsShown() and f.cap.label:IsShown() and f.cap:GetText() == "3" and f.repeats.text == L.BTY_RP_EACH, "each head: the daily cap, 3 by default")
f.expiry.scripts.OnClick(f.expiry)
assert(#STUB.lastMenu.entries == 6 and STUB.MenuEntry(L.BTY_EX_1D) and STUB.MenuEntry(L.BTY_EX_4W) and STUB.MenuEntry(L.BTY_EX_NONE), "six choices")
STUB.MenuEntry(L.BTY_EX_3D).cb()
-- nothing to pay: refused, the form stays
f.post.scripts.OnClick(f.post)
assert(f:IsShown() and #BT.List() == 0, "nothing to pay: still open")
f.gold:SetText("250"); f.dkp:SetText("15"); f.cap:SetText("2"); f.note:SetText("campea el cruce")
f.post.scripts.OnClick(f.post)
local b = BT.List()[1]
assert(not f:IsShown() and b and b.n == "Malo Feo" and b.go == 250 and b.dk == 15 and b.rp == "each" and b.cap == 2 and b.nt == "campea el cruce" and b.e == GetServerTime() + 3 * 86400, "posted as written")
assert(ns.WantedPoster.frame:IsShown() and ns.WantedPoster.id == b.id, "its poster opens")
-- from "Post bounty" in the bounties view: empty; a guild at war
WV.view = "bounties"; B.Refresh()
WV.addButton.scripts.OnClick(WV.addButton)
assert(f:IsShown() and f.name:GetText() == "" and f.gold:GetText() == "", "empty")
f.kind.scripts.OnClick(f.kind)
STUB.MenuEntry(L.BTY_KIND_GUILD).cb()
War.Declare("Los Rojos")
f.name:SetText("Los Rojos"); f.dkp:SetText("30")
f.expiry.scripts.OnClick(f.expiry); STUB.MenuEntry(L.BTY_EX_NONE).cb()
f.post.scripts.OnClick(f.post)
local g = BT.For(nil, "Los Rojos")
assert(not f:IsShown() and g and g.t == "g" and g.n == "Los Rojos" and g.dk == 30 and g.rp == "once" and BT.NoDate(g), "a guild at war, no date")
STUB.iAmOfficer = false
