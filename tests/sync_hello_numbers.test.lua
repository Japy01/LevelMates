-- A hello's summary is "type:count:sum" with whole numbers: the receiver reads it with %d+. The sum is computed with
-- floats; Lua 5.1 (the game) prints them bare, Lua 5.3 (these tests) as "123.0", which made every hello unreadable
-- here and every type look different, so the harness answered catch-ups the game never sends. Formatted with %d, the
-- text is the same in the game and readable here.
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local S, C = ns.Sync, ns.Comm
S.Define("tnum", { class = "board", life = 3600, fields = { n = C.V.text(40) }, required = { "n" } })
S.Put("tnum", "a1", { n = "x" })
STUB.Advance(5)
local first = #STUB.sent
assert(S.Hello())
STUB.Advance(2)
local parts = 0
for i = first + 1, #STUB.sent do
	local kind, f = C.Decode(STUB.sent[i].msg)
	if kind == "hi" then
		for part in f.s:gmatch("[^,~]+") do
			assert(part:match("^[%w_]+:%d+:%d+$"), "a part the receiver cannot read: " .. part)
			parts = parts + 1
		end
	end
end
assert(parts > 0, "a hello went out")
-- the same summary from a guildmate: nothing differs, nobody claims an answer
local n, sum = S.Digest("tnum")
first = #STUB.sent
STUB.Receive(C.PREFIX, C.Encode("hi", { s = "tnum:" .. string.format("%d:%d", n, sum) }), "GUILD", "Mario-Testrealm")
STUB.Advance(10)
for i = first + 1, #STUB.sent do
	local kind, f = C.Decode(STUB.sent[i].msg)
	assert(not (kind == "hc" and f.t == "tnum"), "claimed an answer for a type that matches")
end
