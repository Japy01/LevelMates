-- The stub keeps every chat line said (a poster is 3-4 lines), and can block chat as the game blocks a protected
-- action (spec 2026-12-01-levelmates-war-list-design, phase 2)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
SendChatMessage("uno", "GUILD"); SendChatMessage("dos", "GUILD")
assert(#STUB.chats == 2 and STUB.chats[1].msg == "uno" and STUB.chats[2].msg == "dos" and STUB.lastChat.msg == "dos", "every line, in order")
local blocked
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_ACTION_BLOCKED")
f:SetScript("OnEvent", function(_, _, addon, what) blocked = addon .. ":" .. what end)
STUB.blockChat = true
SendChatMessage("tres", "GUILD_DISCORD")
STUB.blockChat = nil
assert(blocked == "LevelMates:SendChatMessage()" and #STUB.chats == 2 and STUB.lastChat.msg == "dos", "blocked: the event, nothing said")
