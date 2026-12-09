// Fails if a protected/click-only action appears outside an OnClick / slash / menu handler, or if the
// addon touches combat APIs. Static, conservative: a hit means "look at it".
//   node tests/policy.test.mjs [addon-dir]   (default: LevelMates)
import fs from 'node:fs';
import path from 'node:path';
const dir = process.argv[2] || 'LevelMates';
const CLICK_ONLY = /\bpcall\(\s*SendChatMessage\b|\b(SendChatMessage|C_PartyInfo\.InviteUnit|InviteUnit|QuestLogPushQuest|ChatFrameUtil\.SendTell|ChatFrame_SendTell)\s*\(/;
// the war list's own chat (bounties: guild chat and Discord lines) goes through ns.SendChat: in its files that too is
// click-only (spec 2026-12-01, phase 2)
const WAR_FILE = /^(War|Bounty|WantedPoster)[^/]*\.lua$/;
const WAR_CHAT = /\bns\.SendChat\s*\(/;
// The one reply without a click (spec 2026-12-08, block 4; README, !info): an officer who turns on "Answer !info" (their
// own setting, per character, off by default) has Info.lua whisper one line back to the guildmate who asked. So: every
// chat send in Info.lua is a WHISPER right under the line "policy: !info opt-in reply", and no other file that hears
// whispers (CHAT_MSG_WHISPER) sends chat at all, so no other auto-reply slips in.
// The bench's "!suplente" (spec 2026-12-08, block 5; README, Bench) is the second and last one, as narrow: the same
// officer's own opt-in setting, heard by Info.lua and answered from its paced queue, its WHISPER right under the line
// "policy: !suplente opt-in reply" in Info.lua and nowhere else; Standby.lua, which keeps the bench list, sends no chat
// at all (tests/policy_bench.test.mjs checks that each of these fails when broken).
const INFO_FILE = 'Info.lua';
const INFO_MARKS = /policy: !info opt-in reply|policy: !suplente opt-in reply/;
const NO_CHAT_FILES = new Set(['Standby.lua']);
// The raid's loot announcements (0.12.1; README, "Inside raids"): an officer setting on the Rules page ("Announce":
// raid by default, a raid warning, the guild, or "No", which turns it off) has the raid leader's client say each boss's
// points and the master looter's each item given, from a timer after the fight, without a click. So: every chat send
// in LootAnnounce.lua sits right under the line "policy: loot announce (officer setting)" and is never a whisper, the
// file hears no whispers, and that marker is in no other file (tests/policy_announce.test.mjs breaks each of these).
const ANNOUNCE_FILE = 'LootAnnounce.lua';
const ANNOUNCE_MARK = /policy: loot announce \(officer setting\)/;
const ANY_CHAT = /\bns\.SendChat\s*\(|\bSendChatMessage\b/;
let bad = 0;
// every .lua of the addon, subfolders too (Locales/), as paths relative to it ("WarDeath.lua", "Locales/enUS.lua")
const luaFiles = (sub = '') => fs.readdirSync(path.join(dir, sub), { withFileTypes: true }).flatMap(e =>
  e.isDirectory() ? luaFiles(path.join(sub, e.name)) : e.name.endsWith('.lua') ? [path.join(sub, e.name).split(path.sep).join('/')] : []);
for (const f of luaFiles()) {
  const lines = fs.readFileSync(path.join(dir, f), 'utf8').split(/\r?\n/);
  const hearsWhispers = lines.some(l => /CHAT_MSG_WHISPER/.test(l));
  lines.forEach((line, i) => {
    if (ANNOUNCE_MARK.test(line) && f !== ANNOUNCE_FILE) { bad++; console.error(`${f}:${i + 1}: the loot announce marker outside ${ANNOUNCE_FILE}: ${line.trim()}`); }
    if (ANY_CHAT.test(line) && !/^\s*--/.test(line)) {
      if (f === ANNOUNCE_FILE) {
        if (hearsWhispers || /"WHISPER"/.test(line) || !ANNOUNCE_MARK.test(lines[i - 1] || '')) { bad++; console.error(`${f}:${i + 1}: the loot announcements send only their marked lines, never a whisper: ${line.trim()}`); }
      } else if (f === INFO_FILE) {
        if (!/"WHISPER"/.test(line) || !INFO_MARKS.test(lines[i - 1] || '')) { bad++; console.error(`${f}:${i + 1}: !info and !suplente send only their marked whispers: ${line.trim()}`); }
      } else if (NO_CHAT_FILES.has(f)) { bad++; console.error(`${f}:${i + 1}: the bench sends no chat (its reply is Info.lua's): ${line.trim()}`); }
      else if (hearsWhispers) { bad++; console.error(`${f}:${i + 1}: chat from a file that hears whispers (only Info.lua's opt-in reply may): ${line.trim()}`); }
    }
    if (CLICK_ONLY.test(line) || (WAR_FILE.test(f) && WAR_CHAT.test(line))) {
      // allowed only inside functions whose name says click/menu/slash, or the Board/Help action helpers
      const ctx = lines.slice(Math.max(0, i - 12), i + 1).join('\n');
      const ok = /OnClick|OnAccept|EditBoxOnEnterPressed|CreateButton\(|ns\.Slash\(|function [A-Z]\.(Invite|Whisper|Coming)\b|policy: click paths only/.test(ctx);
      if (!ok) { bad++; console.error(`${f}:${i + 1}: click-only action outside a click handler: ${line.trim()}`); }
    }
    if (/COMBAT_LOG_EVENT|UNIT_SPELLCAST|UNIT_AURA|C_UnitAuras|C_Spell\.GetSpellCooldown/.test(line)) { bad++; console.error(`${f}:${i + 1}: combat API: ${line.trim()}`); }
    // Reassigning one of the game's own global tables from addon code taints it: every Blizzard read afterwards runs
    // tainted, and pressing Escape (the game menu cancels a cast first) got "LevelMates has been blocked" in 0.12.1
    // from `StaticPopupDialogs = StaticPopupDialogs or {}`. Add entries to them; never assign the table itself.
    if (/^\s*(StaticPopupDialogs|UISpecialFrames|UIPanelWindows|SlashCmdList|ChatTypeInfo|ChatFrame_AddMessageEventFilter|GameTooltip|UIParent|_G)\s*=(?!=)/.test(line)) { bad++; console.error(`${f}:${i + 1}: reassigns a game global (taints it): ${line.trim()}`); }
    // the one written exception (spec 2026-12-01, README Privacy): the death recap, read once after dying, only in the
    // addon's own WarDeath.lua; any mention elsewhere (C_DeathRecap, DeathRecap_GetEvents, DeathRecapFrame…) fails
    if (/DeathRecap/.test(line) && f !== 'WarDeath.lua') { bad++; console.error(`${f}:${i + 1}: DeathRecap outside WarDeath.lua: ${line.trim()}`); }
  });
}
// Bindings.xml may only call global functions the addon defines.
const bindingsFile = path.join(dir, 'Bindings.xml');
if (fs.existsSync(bindingsFile)) {
  const lua = fs.readdirSync(dir).filter(f => f.endsWith('.lua')).map(f => fs.readFileSync(path.join(dir, f), 'utf8')).join('\n');
  const body = fs.readFileSync(bindingsFile, 'utf8');
  for (const m of body.matchAll(/>\s*([A-Za-z_][\w.:]*)\s*\(/g)) {
    const fn = m[1];
    if (!new RegExp(`function\\s+${fn.replace('.', '\\.')}\\s*\\(`).test(lua)) { bad++; console.error(`Bindings.xml calls ${fn}(), which no Lua file defines`); }
  }
  if (!/<Binding\b[^>]*\bname="[A-Z0-9_]+"/.test(body)) { bad++; console.error('Bindings.xml has no <Binding name="...">'); }
}
// every dungeon name key must exist in both locale files
const dungeonsFile = path.join(dir, 'Dungeons.lua');
if (fs.existsSync(dungeonsFile)) {
  const keys = [...fs.readFileSync(dungeonsFile, 'utf8').matchAll(/key\s*=\s*"([A-Z0-9_]+)"/g)].map(m => m[1]);
  for (const loc of ['enUS.lua', 'esES.lua']) {
    const text = fs.readFileSync(path.join(dir, 'Locales', loc), 'utf8');
    for (const k of keys) if (!new RegExp(`L\\.${k}\\s*=`).test(text)) { bad++; console.error(`${loc} lacks ${k}`); }
  }
}
if (bad) process.exit(1); else console.log('ok policy');
