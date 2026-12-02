-- A whisper that did not get through (its target logged off, the queue dropped it) does not make me send my whole
-- state to the guild. Whole-state senders (my recipe book, my build, my points…) mark themselves pending when the queue
-- drops one of their messages; since a dropped whisper is reported too (a catch-up record must be told), a recipe
-- refresh whispered to one guildmate who then logged off sent the whole recipe book to GUILD. LM_COMM_DROPPED now
-- carries the whisper's target, and those senders ignore a dropped whisper.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
STUB.memberInfo = { Mario = { presence = 1 }, Luis = { presence = 1 } }
ns.Roster.InvalidateGuildRoster()
local P = S.Personal("pal", function() return { p = 1 } end, { enabled = function() return true end })
P.Mark(); STUB.Advance(2)
assert(not P.IsPending(), "out")
local function toGuild(from) local n = 0; for i = from + 1, #STUB.sent do local s = STUB.sent[i]; if s.chatType ~= "WHISPER" and C.Decode(s.msg) == "pal" then n = n + 1 end end; return n end
local events = {}
ns.On("LM_COMM_DROPPED", function(kind, target) events[#events + 1] = { kind = kind, target = target } end)
STUB.lockdown = true
assert(C.Whisper("pal", { p = 1 }, "Luis"), "queued")
C.CancelTarget("Luis")   -- Luis logged off: the whisper is dropped
STUB.lockdown = false
assert(not P.IsPending(), "a dropped whisper does not mark my whole state pending")
assert(#events == 1 and events[1].kind == "pal" and events[1].target == "Luis", "the drop names its target")
local n = #STUB.sent
ns.Fire("LM_HB_SENT"); STUB.Advance(5)
assert(toGuild(n) == 0, "nothing to the guild: " .. toGuild(n))
-- a dropped guild message still does
ns.Fire("LM_COMM_DROPPED", "pal")
assert(P.IsPending(), "a dropped guild message marks it pending")
