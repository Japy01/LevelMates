# Changelog

## 0.13.0

- **Raid loot is gone from the addon.** No Loot page in the Guild tab, no master looter's window, no loot cards, no live sessions, no points books (DKP, EPGP), no Suicide Kings lists, no reserves or SR+, no bench points, no loot announcements in chat and no `!info` / `!suplente` whisper replies. Their options and commands went too (`/lm banda`, `botinreglas`, `botinmodo`, `tarjeta`, `raidexport`, `info`, `suplente`). The wall's rare loot, the wishlist's loot alerts and the raid requirements stay.
- **Nothing already written is deleted.** The points, awards and rules each client holds stay in its saved data, unused: going back to 0.12.2 shows them again (what that client missed meanwhile comes from guildmates still on 0.12; records that expired are gone).
- **Mixed versions**: a client on 0.13 ignores the loot records and sessions of older clients, so it sees no card and takes no points. An officer on 0.13 no longer writes the points of a raid.
- **War bounties pay gold only**: the form has no DKP box. A bounty posted by an older version still shows its DKP; whoever accepts a claim on it is told to note them by hand.
- **Officer ranks** (the ranks that count as officers in the addon) moved from the loot rules to Guild > Recruit, for officers.
- Whoever had the Loot page open last finds the Guild tab on the wall.

## 0.12.2

- **Fixed: "LevelMates has been blocked from an action only available to the Blizzard UI" when pressing Escape** (0.12.1). The points reset's code reassigned the game's own table of confirmation dialogs (`StaticPopupDialogs = StaticPopupDialogs or {}`); although it left it the same, the game then counted the table as touched by the addon, and the Escape key's game menu (which first cancels a cast or a spell's targeting) was blocked and blamed on LevelMates. The line is gone, and the policy test now refuses any line that reassigns one of the game's global tables.
- **The Standings say whose rules they are**: once the guild's rules have arrived, the Loot page's Standings name who saved them, the mode (EPGP, DKP, SK…) and the date ("Rules by Pruden Baldarra (EPGP), from 08/12/2026"), so a member can tell the officer's rules reached them; before, only their absence was said.

## 0.12.1

- **Loot records over the raid channel inside instances.** The game blocks guild addon messages inside instances, so everything written during a raid (boss and attendance points, awards, EPGP entries, SK moves, SR+ records, bench points, the rules) used to reach everyone only after the raid left the instance. Now each loot record written inside an instance also goes to the group at once over RAID/PARTY: raid members see their points and the history straight away; the rest of the guild still gets them when the writer leaves the instance, as before (once: the later guild copy is already known to the raid members and is ignored). Only the loot types go to the group (lk, la, lro, lr, lrl, lp, lru, lrx, le, lgp, lre, lgs, lrd, ldd, lsko, lsk, lsb, lsr, lrh, llk, lsu, lsw, lan), only from and to guildmates in the group, and only the sender's own records (a record naming another owner over the raid channel is dropped), with the same checks as a guild record (who may write each one). They share the send queue's allowance (a boss kill's dozens of entries go 10 at once, then one a second) and always leave room for the live loot session (its messages go first, and a throttled one is retried after a second instead of 30), wait out combat and boss encounters (a boss fight drops addon messages silently) and retry under a lockdown, for ten minutes at most; out of the instance the guild copy does it.
- **Catch-up inside the raid.** Whoever reloads, logs in or joins the group inside the instance asks the group a few seconds later (a new message, lgq) with the newest loot change and the newest rules change they hold; the group leader's client, with tonight's raid open, whispers back the raid's records changed since and the rules records newer than theirs, three players at a time (the others wait their turn). Once a minute per player; someone up to date (ten players zoning in, a corpse run after a wipe) gets nothing. A request held through a long boss encounter is asked again after it. Only the group leader answers, so a leader without this version (or without the addon) leaves late joiners to get them after the exit, as before.
- Older versions in the raid ignore the raid channel's records and the new request, and get everything after the exit, as in 0.12.0.
- **The loot card shows the item's description**: its full tooltip beside the card (a tooltip of the card's own, at 95%, with the compare tooltips where the client has them), for the first item still to answer; click another item to see it; hidden when the card hides or shrinks. A personal option, on by default ("Always show the item's description on the loot card"); off, the description shows on hover only (which never worked: fixed). Each row also says the item's level and slot and, in red, "You can't use this item" when the client's tooltip has a red line, and a line under the title gives your PR (EPGP), DKP balance or SK place.
- **The master's prices travel with the session**: the card showed prices from each candidate's own copy of the rules ("Off-spec (0 GP)" where the master's said 50%). The master now sends each item's main and off-spec cost (EPGP's GP, a fixed DKP price) right after the session (a new message, lsp; older versions ignore it and price on their own), and the card shows those.
- **A notice when you receive points or items** (Options > Notices, "Tell me when I receive points or items", on by default): EP, GP and DKP written for you (the bench's too), EPGP's weekly decay, an item given to you or an SK win shows once in chat (and on screen and in the tray when those are on) with a short sound, "+10 EP · Lucifron", "+56 GP · [item]"; records in the same second make one line, and a charge and its award a few seconds apart name the item once. A catch-up of old records says nothing (only those written in the last ten minutes).
- **The raid leader announces in chat** (Guild > Loot > Rules, "Announce": raid by default, raid warning, guild or no; officers): the raid leader's client says each boss's points ("[Forever Guild] Lucifron: +10 EP to 25 in the raid (+10 to 3 on the bench).") and the attendance at the close; the master looter's client each item given ("[Forever Guild] Ana gets [item] for 56 GP (main)."; SK: down the list). Never during a boss fight or encounter (after it), 1.5 seconds apart, once per event; a raid warning only from the leader or an assistant (anyone else's goes to raid chat). A new record (lan): older versions ignore the setting and announce nothing. The leader's client announces as it decides the points, also when an officer posts them later on its behalf. The policy test allows these lines only in LootAnnounce.lua under its marker.
- **Officers by rank, the same rule for everyone.** An officer whose rank the game's community did not map to "leader" could write rules and points that every other client refused (his client trusted the game's officer flag, the others the community role): six guildmates on the same version never saw an officer's EPGP rules nor 125 entries. Now writers and receivers judge alike: the guild master, a community leader, a rank with officer permissions in the game's rank flags (officer chat or officer notes), or a rank in the guild's own list of ranks that count as officers in the addon (Guild > Loot > Rules, "Officer ranks...", a new record, lof: officers edit it; who changed it and when is shown; the guild master always counts; a change leaving nobody but the guild master as an officer is refused). A client that cannot read the rank flags grants nothing by mistake: then the roles and the list. The summary names the ranks that count. The list goes ahead of the other types in a catch-up, and hearing it brings a hello a little later, so ledger entries refused before it arrived are asked again; an officer's client saves it again before its year runs out; the rank permissions are read again when the guild's ranks change. Two officers saving different lists at once: the newer wins everywhere once both arrive (the guild master saving it again settles any doubt). **Upgrade note:** someone who counted as an officer only through the game's own officer flag now needs their rank to have officer permissions or to be in the list, for their local officer features too; update the officers first: a guildmate still on 0.12.0 judges officers the old way and keeps refusing a list- or permission-only officer's records until they update.
- **The rules' arrival made visible.** Without any of the guild's rules records, members see "No rules saved yet (or they are on their way): the defaults are shown" on the Rules page and the Standings, and officers "Save the rules so they reach the guild" (instead of a silent default page); once they come, the page says whose and when. **Resend rules and points** (officers, once every 5 minutes): every guildmate online, and the officer, says hello a few seconds later (a new message, hq), so whoever lacks rules or points gets them by the usual catch-up.
- **Reset points** (Guild > Loot > Rules, officers): EPGP, DKP or both to 0, confirmed by typing BORRAR / DELETE. Ordinary adjustment entries (reason "Points reset"), so 0.12.0 clients see the same zero balances; decimals left by a decay end at exactly 0; the history stays; a retry writes nothing twice; nobody's DKP goes below 0; refused inside an instance (another officer's entries would not reach you there), and the confirmation warns when that book was already reset in the last day (two officers resetting before seeing each other's would subtract twice); Enter in the box confirms; each player's notice says "Your points were reset" (only for real reset entries).
- **Rules page**: only the rows the chosen mode uses: the council's answers and who votes only in council, the minimum bid only in DKP with a sealed bid, reserves per person only with a roll or the council. The summary likewise no longer mentions reserves in the other modes. Who votes no longer shows in every mode. The reserves label is shorter ("Max reserves") and no longer runs into its box.

## 0.12.0

- **EPGP** (Guild > Loot > Rules, mode EPGP): effort points (EP) from the same boss and attendance points as DKP, gear points (GP) for what each one gets, and priority PR = EP ÷ (GP + base GP). Its own book, apart from DKP. GP prices come from a formula (item level, quality, slot) and officers can set special prices; an off-spec win pays a percent. In the live session each candidate answers main, off-spec or pass with the price on the button; the master's window orders main by PR, then off-spec, and fills in the cost. A weekly decay (10% by default) is applied by an officer from a reminder on reset day, once a week; it applies to everything written before that week's reset, even if the click comes later, and a refund sits at its original entry's time. The reset's day and hour are set on the Rules page, with EU (Wednesday 07:00 UTC, the default) and US (Tuesday 15:00 UTC) presets; officers can edit the formula's slot factors. Standings show EP, GP and PR; officers post and undo EP/GP entries; tooltips show an item's GP. Everything is set from the Rules page. Officers and raiders need this version in EPGP: older clients do not see EPGP sessions. With mixed versions, an officer or raid leader on an older version still writes DKP during an EPGP raid (boss points, loot sessions), so everyone in the raid should update.
- **DKP variants** (Guild > Loot > Rules, mode DKP): every option is an officer's setting with a default. How items go: a sealed bid as before, or a fixed price from the EPGP price table (formula and special prices), where the winner is the one with the most points, a roll among those who can pay (the card rolls /roll 100 with the answer) or the master's choice, and an off-spec win pays a percent of its own. The card shows "Main (56 DKP)" and "Off-spec (28 DKP)"; the master's window puts main who can pay first, those who cannot in grey, then off-spec, and fills in the cost (an unknown price is typed; 0 gives it free). Zero-sum: what the winner pays is shared among the others present, everyone present, or those who asked and did not win, as ordinary adjustments; cancelling or correcting the award takes them back. Weekly decay: a percent of every positive balance as one entry per person, applied by an officer from a reminder on EPGP's reset day, once a week; it cuts the balance at the week's reset (an earlier week's decay applied late counts in it), not at the click, and a decay that stopped half-way is completed from the Rules page. Mixed versions: at a fixed price everyone in the raid needs this version (older versions do not see the loot card); older versions add the zero-sum shares and the decay into the same balances, and an officer on an older version who cancels a shared award gives back its cost but not the shares (cancel it from this version, or undo the shares by hand).
- **SR+** (Guild > Loot > Rules, mode roll or council): each time someone reserves the same item and does not get it, their roll for it gets a bonus. Every rule is an officer's setting with a default: on or off (off), the bonus per time (10, 1-100), its cap (50; 0 for none, up to 500), what counts as a time (a week from EPGP's reset, or a round of reserves), what breaks the count (by default only reserving another item instead; or any raid you are at without reserving it; or nothing), how many times away in a row it allows (3), whether rolling with the bonus spends it (off), and a tie on the total (those tied roll again, or the higher bonus wins). The history is written at the round's lock, the first loot of the night or the round's close (closing is a lock too), from the reserves standing then (within each person's limit), only for the players in the group, by an officer's client in the group (the master looter's is one): reserving and taking back before it count for nothing, a reserve after it shows but adds no bonus or priority, a close away from a group writes nothing, and a round that expires with neither loot nor a close leaves nothing. Reserve before the first loot. The lock's time is shared among officers (the earliest wins). By weeks, only each player's first round of the week counts. An award's reset is kept in its own record, so it outlives the 500 awards a newcomer receives; a cancelled or corrected award stops resetting. A live award of the item starts the count again; the history lives as long as an award (180 days). The reserver's card shows "Roll (+20)" (the game's /roll 100, once an item); the master's window puts the reservers first by roll + bonus ("63 + 20 = 83"). A tie on the total with "Roll again" is rolled again in chat: each tied player's next /roll is their tie-break ("tie-break: 55"), nobody wins until all of them rolled. When the item is given (a click or the master loot's hand-over), every 100 roll of a reserver is recorded, verified or not. The Reserves view shows each reserve's bonus and the item's tooltip yours. Not with DKP or EPGP. **Verified rolls**: in every roll the master's window ranks (a roll session, SR+, a fixed DKP price decided by a roll), only a player's first roll line after the item was offered counts; an answer whose number is not that line's is marked "63?" (with a tooltip) and ranks after the seen ones, and more rolls are marked "×3". Council members see the same marks and order (a new message older versions ignore). Mixed versions: older versions see the reserves as before and roll without the bonus; the bonus and the verification are the master's, so the master needs this version.
- **Suicide Kings (SK)** (Guild > Loot > Rules, mode Suicide Kings): an ordered list; whoever answers for an item and stands highest gets it and drops to the bottom. Every rule is an officer's setting with a default: one list or two (main and off-spec, each with its own order; one), the winner drops to the bottom of the whole list or only past those present (the absent keep their place; the whole list), newcomers at the bottom or at a seeded random place (the bottom), and automatic entry of guildmates in the raid who are on no list (on). The list is a book of moves (add, remove, move, win, reset) every client replays in the same order (the move's time, then its id), so two officers writing at once converge; a long reset travels in several records. Guild > Loot, view "SK list": place, name, last item won; officers move people up, down or to a place, add, remove and reset it (alphabetical, random, or as it stands), always after a confirmation; copy for Discord; the item's tooltip says your place. In the live session the card shows Main (#N), Off-spec (#N) and Pass; the master's window orders main by the main list, off-spec by theirs, the silent, passes, with no cost; Give records the win in the answer's list. A cancelled award puts the winner back; a correction moves the win to the new winner at the original's moment. EPGP and SK are never both on (choosing one turns the other off; crossed choices go to the newer). Once a year (300 days after the last reset or the first entry) an officer's addon saves the list as it stands by itself, before its moves expire, and tells the officers. Group names and master loot candidates keep the surname ("Name Surname"). An item handed out from Blizzard's own master loot dropdown, not the addon's Give, records no SK win. Mixed versions: older versions do not see SK sessions (`ls.m = "sk"`, refused whole as epgp and dkpfix), run their own sessions in the previous mode, and switching to council, DKP or a roll from an older version leaves SK on for this one.
- **!info by whisper** (Guild > Loot > Rules beside Save, or `/lm info`): each officer's own setting, off by default, per character and guild. A guildmate who whispers one of the officer's words (`!info !dkp !ep !sk` by default) gets one line back: the DKP balance, EP/GP/PR, the SK places, the SR+ bonus of this round's counted reserves, or "no points recorded". Only guildmates, one reply at least every 1.5 seconds, once a person every 30 seconds, 20 a minute in all, never in a boss fight (the reply waits for its end; a question waits two minutes at most). A word that asks must start with a sign (`!`, `?`, `.`). The one chat line the addon sends without a click; the policy test allows only this marked whisper.
- **Bench points (standby)** (Guild > Loot > Rules in EPGP or DKP, section "Bench"): players waiting outside the raid get a percent of the boss and attendance points. Every rule is an officer's setting with a default (a new record, lsb): on (yes), percent of a boss (100) and of the attendance (100), rounded down (0 writes nothing), the book (EPGP and DKP, or EPGP only: then a DKP raid gives the bench nothing), online in the guild at the kill (yes). The raid leader's client writes them with each boss and at the close, at once with the present ones and in the book chosen at the kill, reason "Bench · boss" / "Bench · attendance raid", each with its own operation id (the present one's plus ":bench"): retries never repeat them, and someone who comes in from the bench is paid as present from that boss on and as bench before, never both. The list belongs to the open raid (gone at the close; joining the group takes a name off). Guild > Loot, view "Bench": name, earned tonight, since when, how; officers and the raid's leader add by name (the start of a guildmate's name completes it); taking off and emptying ask for a confirmation; members read who was paid as bench in the last raid; Discord copy; the night's copy lists the bench. A leader who is not an officer delegates the bench's entries in a new message, dkb (acknowledged with dkbk); older officers ignore it and the request goes on to the next officer; the officer takes the names chosen at the kill even if the group changed since. Automatic points nobody accepted in 7 days are given up with a notice to the leader. A raid leader who is not an officer opens and closes their raid from Guild > Loot or `/lm banda`, so the attendance goes out while they lead (a dissolved group closes the raid without attendance). An unreadable guild list at a kill drops no bench name. A manual adjustment whose reason starts with the bench mark shows as bench in the views (balances unaffected). SK and SR+ never involve the bench. The summary says it in a sentence.
- **!suplente by whisper** (Guild > Loot > Rules under "Answer !info", or `/lm suplente`): each officer's own setting, off by default, per character and guild. A guildmate who whispers `!suplente` or `!bench` (configurable, each word starting with a sign) goes on the officer's open raid's bench list (a raid opens for it in a raid group); `!nosuplente` / `!nobench` (or the officer's own words) take them off; one whisper back says where they stand; in a raid someone else leads nobody is added and the reply names the leader. The replies share !info's queue and limits; the list changes at once. The policy test allows this second marked whisper in Info.lua only, and Standby.lua sends no chat.
- A raid leader who is not an officer and has a "Name Surname" member in the raid gets the boss and attendance points posted again: the officer accepts the full name (since group names keep the surname, the whole request was refused and kept rotating). Only the receiver's check changed.
- Recruit > Inactive dates a new member from a fresh read of the guild list, and the SK snapshot's daily check no longer reads the guild list in guilds with no SK list.
- Guildmates now see a group as soon as they log in, even when its creator's addon was busy. Every 10-12 minutes each player re-sends a summary of what they hold; the summary of the wall and of what only officers relay (builds, wishlists, macros, bounties and claims, war lists, announcements, raid requirements) could never match between two players (the wall hands over its 40 newest entries but the summary counted all of the last two days; officers relay those records, members do not), so every summary brought whole batches of whispers again. That kept the send queue full (300 waiting, thousands dropped) and new things (a group, a join, a catch-up answer) were dropped from it. For those types the summary now covers only what a catch-up can hand over, so guildmates who hold the same send nothing. Every other type keeps the 0.11.0 summary, so guildmates still on 0.11.0 or older still match on them; on the types above they keep sending the old summary until they update, and are answered as before.
- A catch-up goes out in slices as the send queue drains (at most 20 waiting), newest first, so a long one (a loot ledger of hundreds of entries) no longer overflows the queue by itself and pushes other messages out. Runs and joins are handed over before it, and a guildmate already handing one over is not joined by a second one doing the same.
- A member or hunter who holds guildmates' builds or bounty claims (which only officers relay) hands over their own: an officer who logs in later gets claims made while no officer was online, and one who missed a build gets it from its owner.
- A run made days ahead is handed to a late login even after many runs were cancelled since.
- A full queue no longer fills itself with copies of your own records (each drop used to queue all of them again); a record the server refused, or one of whose pieces was dropped, goes again whole with the next heartbeat; and a player whose queue is backed up leaves catch-up answers to guildmates with room.
- A guildmate logging in is no longer kept 10-12 minutes from a run or a note because the first to answer held only part of it (someone who had just logged in herself): once that partial answer has arrived, the guildmate holding more is asked.
- Catch-ups take turns: a long one (a loot ledger of hundreds of entries) no longer holds back the war lists, bounties, notes or recipes asked for by the same or another guildmate, which used to wait 10 minutes behind it and were then dropped unsent. Runs and joins still go first. Two guildmates who claimed the same catch-up at once no longer both send it, a catch-up stuck in a full queue is left to others, and a guildmate still catching up on something leaves answering for it to others.
- Your own builds and bounty claims, which you hand over when you cannot answer for everyone's, are not claimed as a whole catch-up (that made the officers step back), and go to a guildmate again only when they changed: with no officer online every summary brought them all again.
- Runs still to come are handed over before cancelled ones; no catch-up starts inside an instance; a whisper the queue dropped (a recipe refresh to someone who logged off) no longer sends your whole recipe book or build to the guild.
- A catch-up still hands over a bounded number of bounty claims (the newest 300) and decisions (the newest 500): one older than that which a guildmate missed is not repaired by a catch-up, as in 0.11.0.
- `/lm informe` says what fills the send queue: what waits, what was dropped and what went, by kind (">kind" is a whisper), and the server's retries (a message the server refused counts once, as dropped); for an action the game blocked without any line of ours, it also shows the game's path that made the call.

## 0.11.0

- **Bounties** (Guild > War > Bounties): the guild master and officers put a price on a listed killer's head or on a guild at war: gold and/or DKP, once or each head (with a daily cap per hunter), ending in 1 day to 4 weeks or with no date. A **wanted poster** shows to everyone online (Options > Notices > "Show wanted posters"); notices and sightings of that enemy say the reward.
- **Claim bounty**: kill an enemy with a bounty while they are your target and you were fighting in the last 10 seconds (only your target's death and your combat flag are looked at, never the combat log), and claim it then or from the tab for 15 minutes. Officers accept or reject (a claim accepted by the hunter himself shows as "self-approved"): accepted DKP goes to the loot book once, accepted gold is owed until marked paid (the addon never moves gold). The tab lists the claims, the gold owed and the hunters; the wall says who put a price on a head and who claimed it.
- **Announce it**: officers say a bounty or a claimed head in guild chat (the poster in a few lines) or in the guild's Discord channel with a `[LMB1 ...]` line for a bot (docs/discord-tag.md), each from a click.

## 0.10.0

- **War list** (Guild > War): the guild's killers and the guilds at war, plus your own list (this account only, never sent). Anyone adds a player who killed them, one record per victim, summed for the guild; whoever added it removes their own and officers remove any. Only the guild master and officers declare and end wars; any member of that guild counts.
- **Who killed you**: after a death to a player outside battlegrounds and arenas, a box asks where to add the killer (your list, the guild's, or no) with an optional note; a killer already on the guild's list just counts one more death, sent to the guild only while "My deaths on the wall" is on (off: a chat line and your own list's count, if they are on it). It reads the game's death recap once after you die, the one written exception to "no combat data" (README, Privacy). By hand: `/lm guerra apuntar [hermandad] [name][, note]` and `/lm guerra quitar <name>`.
- **When one is near**: a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy, each with its switch under Options > Notices > War list. While "Appear on the board" is on, the guild hears where they were seen (the zone, and a [Waypoint] link only when whoever saw them has "Share my position" on); sightings wait a moment, at most 5 of yours every 30 seconds and one per guild at war and zone every 5 minutes for its unlisted members.

## 0.9.2

- Send every page of a large sync summary in one recovery round so stale raid requirements can be repaired immediately.

## 0.9.1

- Stop queued addon whispers when a guildmate disconnects or the server reports that the player cannot be found.
- Avoid repeating a catch-up batch while messages of the same type are still queued for that guildmate.
- Send a bounded, rotating sync summary when the full summary exceeds the message limit.
- Show each shared quest notice once per guildmate and quest during a session.

## 0.9.0

- Recover guild recipe books, shared builds, wishlists, macros and restricted announcements from eligible guild peers, including withdrawals.
- Browse profession recipes with optional LibProfessionDB, inspect item tooltips and open or copy material lists.
- Retry automatic DKP batches without double-crediting recipients and delegate requests to officers, with review for requests from outside their raid.

## 0.8.0

- **Guild Crafts**: online crafters appear first, with clearer recipe snapshot dates. Search by item name, link or ID. Crafting requests open an editable whisper draft or give you text to copy into in-game mail for an offline crafter.
- **Recipe updates and recovery**: newly learned recipes can be shared with the profession window closed when the game provides the necessary data. Selecting a profession can recover saved recipe books from online guild peers, keeping their original author and receipt time.
- **Guild announcements**: a dedicated board for public and rank-restricted posts, with author, date and withdrawal. The guild master can delegate restricted-post moderation from Options > Guild.
- **Guild notices and recruitment**: officers share the last notice and its interval. Recruitment identifies the game's channel type regardless of its local number and shares cooldowns per zone for General and across Trade.
- **Automatic DKP**: only the current raid leader, if they are a guild officer, can award automatic boss or attendance points. Manual adjustment permissions are unchanged.

## 0.7.5

- **Notices are easier to find**: settings are grouped into Display and sound, Guild and groups, Wishlist and loot, and Progress and world. Sound now sits with the other notice settings. Existing preferences are preserved.
- **Raid readiness is accessible from Options**: add consumables by item link or Shift-click, set quantities separately, and include manual instructions. Officers can publish guild requirements for a raid by class, talent tree or role. Guild requirements, current raid-leader additions and personal reminders combine using the highest quantity per item.

## 0.7.4

- **Personal wishlist alerts**: notices when a wished item appears in a group roll or loot window, with separate options under Notices. Need is mentioned only when the game offers it; no automatic rolls.
- **Optional NeedRoll wishlist source**: `/lm wishsource needroll` uses the first ten distinct items of NeedRoll's current list without creating a second editable list. `/lm wishsource local` restores the character's Forever Guild list.
- **Shared raid requirements and private reminders**: `/lm raidready config` opens an editor for officer requirements by raid, class or role, current raid-leader additions, and personal extras. Reports combine the highest required count per item and show carried quantities and missing/unknown data. Personal inventory, access declarations and lockouts stay local.
- **Loot history protected across reloads**: new points entries, item awards and +1 adjustments avoid reusing retained record IDs.
- **Raid loot and points exports**: `/lm raidexport` lists retained raid IDs; `/lm raidexport <ID> text|csv` opens a report including cancellations, corrections, refunds and linked records.

## 0.7.3

- **Every feature is on by default**: sharing your quests, XP per hour and rested XP, names on the map pins, the level bar and the Discord bot tag. Whoever had them off finds them on once after updating, with one chat line naming them (they go off in /lm options); turning one off afterwards sticks. The bot tag stays off for whoever ticked "No bot tag". Debug and the officers' guild chat notice stay off.
- **Guildmates on the map, easier to spot**: each pin is a circle in their class colour with the round class icon inside and their name above in the same colour; a crowd is a gold circle with the count.
- **"No bot tag for me" always wins**, over your own tag and the guild's (it used to cover only the guild's).

## 0.7.2

- **Share my position is on by default**, so guildmates show on the guild map. Whoever had it off finds it on once after updating, with a chat line saying so and where to turn it off (Options > Share > "Share my position"); turning it off afterwards sticks.

## 0.7.1

- **The classic dungeons from 30 to 60** in the group finder, the cards and the chat ads: Razorfen Downs, the Monastery's Armory and Cathedral, Uldaman, Zul'Farrak, Maraudon, the Temple of Atal'Hakkar, Blackrock Depths, Lower Blackrock Spire, Dire Maul, Stratholme and Scholomance. Their level ranges are provisional (the Forever client's minimum, the classic maximum) until checked in the game's journal.
- **Dungeon cards in pages** of 15 (arrows at the top right), opening on the page your level fits: the book keeps its size.
- Chat ads: "DM east" (and west, north, tribute) is Dire Maul; plain "DM" is still the Deadmines.
- **The guild chat notice can say the message of the day**, the guild info, both, or **your own text** (Guild > Recruit > What to say). The message of the day is kept from the moment the game hands it, so a /reload does not lose it.

## 0.7.0

- **Guild info in guild chat, by itself** (Guild > Recruit, officers and guild master): turn it on and the guild's Information text is said in guild chat every 30, 60, 120 or 240 minutes, so whoever is online reads it. Off by default; one officer sends it (the last time is shared), never in combat or in an instance. The only thing LevelMates writes in chat without a click; public channels still need one.
- **Forever's later dungeons** in the group finder, the cards and the chat ads: The Drowned City (35-40), Krol'dok Stronghold (40-45), Alcaz Prison (48-53), Blackmaw Hold (55-60) and Shaper's Terrace (58-60), with Blizzard's level ranges. Their cards show Forever's Eastern Kingdoms or Kalimdor loading screen until each has its own.
- **Forever's raids**: The Barrow Deeps (10 players) and Hyjal Summit (20), opening 9 December.

## 0.6.4

- Fixed: every Home redraw raised the game's "blocked action" dialog (the MOTD was asked through a restricted call; it now comes from the game's own event).
- Fixed: a chat line heard live and the same line from the game's history no longer show twice (the history hands the words as a key string the client paints; such lines fuse by who and when and are never saved).

## 0.6.3

- **Dark theme**, now the default: a near-black page like the game's dungeon journal, text and colours as the game paints them, light thin lines. Parchment stays under Options > The book > Theme.
- The heading sits high on the dark page; a guild sub-tab's subtitle (bank, loot) moved to the heading line, clear of the sub-tab bar; Home's left column shares its height better.
- The chat never shows the game's "unknown entity" placeholder for lines it has not loaded yet; the real text comes in when the game loads it.

## 0.6.2

- **Loot rules as a page** (Guild > Loot > Rules): mode, council answers (BiS, main, minor, off-spec, transmog), points per boss and attendance, lowest quality, minimum bid, reserves per person, time to answer, who answers, who votes; everyone reads the summary.
- **Live sessions** outlive the corpse and a /reload, close by hand or once everything is handed out, take new drops into the same session; a time limit with a countdown on both sides, late answers refused; the master answers for their own drops; **real rolls** (100/50/25) from the game's own roll line; the card queues beyond six items, "pass the rest", reopens (`/lm tarjeta`).
- **DKP**: the master judges every bid (minimum, balance minus other bids) and answers; "you were outbid"; withdraw a bid; reassign an award; points to everyone present; the history paints the proof and filters; "Copy tonight"; an item's tooltip names its last receiver.
- **Council**: officers in the raid see the master's window read-only and vote; a tie disables Give; the master votes too.
- **Reserves**: an officer pastes the list; disputed and over-limit reserves visible to all; the card names who reserved an item. **+1** counts alts and takes adjustments. **Wish priorities** (1 to 3). "Equipped" seen from shared gear. An awarded item in your bags goes into the trade with its receiver. `/lm sim botin`.
- **Chat**: the game's own history for the guild and officer streams, saved across sessions, a date line where the day changes, plain letters, exact class colours on a dark band, chips for all or officers.
- **Recruit**: `{enlace}` puts your community's invite link in the announcement; the reminder's interval on the tab; "post anyway".
- Smaller: `/lm help` lists the commands; Members shows the rank's name and "today"; windows remember their place; Tab between a form's boxes; the addon compartment entry whatever the minimap option; toc category Guild.

## 0.6.1

- **The book feels like the game's own**: its sounds on open, close and tab; the mouse wheel turns pages; dropdowns with the current choice marked instead of buttons that cycled (loot view, quest filter, members view and filter, inactive days, journal filter), and the button names what is shown now; the game's sort arrow on sortable headers; **Members sorts** by name, level, rank or last seen from its headers and has its own headers.
- **Rows with a picture**: the journal, the wall, the goals and the wishes carry an icon per entry; items show their own.
- **One online count** everywhere (everyone online, with or without the addon); Home's stat says how many have the addon.
- **Guild chat window** on the game's chat frame: long lines wrap, the wheel scrolls (Shift: a page), item links show their tooltip, written in ink; link tooltips on Home's chat too.
- **Options > The book**: a slider for how dark the text is, "Reset position"; quiet mode redraws the switches it changes. The hidden addon channel is explained once, in chat, when first joined.
- **Welcome and what's new**: a small window the first time and after an update (`/lm novedades` brings it back).
- **Live loot**: the master's window shows a clock and how many answered, lists those who answered first (BiS, main, minor, bids, rolls, the silent, passes last), names in ink; the candidate's card shrinks to its title line.
- **Home**: the chat panel wraps long lines and scrolls; guildmates without the addon get their class colour from the guild list; a Discord line reads as a sentence; a group card's title no longer runs under its button.
- **Recruit**: `{enlace}`/`{link}` puts your community's invite link in the announcement (kept whole); the reminder's interval is chosen on the tab (5 to 60 min, also the wait between posts); "Post anyway" while the wait holds.
- The guild list is read once per change (roster events, 60 s at most); tests run on every push (CI).
- Fixed: the feedback line could sit under the page art; a marked chip or my role button looked disabled; the minimap button floated on square minimaps; Discord lines now respect chat lockdowns; key bindings listed under "Forever Guild"; the Chat button left the tab bar (the chat lives on Home; `/lm chat` opens the window).

## 0.6.0

- **Raid loot** (Guild > Loot): a points book written by officers (balances are sums, refunds point back, never below zero), item awards with boss, proof and state, soft reserves (a round a night), the master looter's window (candidates with points, +1, wishes and what they wear; a cost and Give from the click), capture in raids (boss kills post points to everyone present, master loot becomes a delivered award, a trade or the loot line delivers, closing the raid posts attendance), **live sessions** over the group channel (a card to answer: main/minor/BiS/pass, a sealed bid, a roll), a hand-over reminder, and the standings to copy for Discord. Commands: /lm banda, /lm botinreglas, /lm botinmodo, /lm sondabanda.
- **Everyone online shows**: Guildmates lists those without the addon under their own heading, Who is where counts their zones, the online pill counts all.
- **Guild chat**: a Chat window (the session's guild, officer and Discord lines, a box to write) and the chat in the middle of Home; My character is off Home for now.
- **Options** tidied: section headers, dropdowns for my role, the language and the transport, a slider for the book's size.
- Fixed: an empty or hidden read of my gear no longer wipes it; it is read again later and the report says how it went.

## 0.5.7

- **Book size**: Options (normal, big, very big), `/lm tamaño 80-150`, and - / + buttons by the close button.
- **Guildmates** lists who was seen today though offline now (grey, with when); when nobody else has the addon, the invite to copy is right there.
- **Home**: bigger panel headings; the four numbers with the icon on the left and one thing each; the wall writes two lines per entry with a short time; Now shows the trainer's spells one per line with icons; the invite lives in Who is where; my panel sums up achievements, guild firsts and my goal; no rested text beside the heading.

## 0.5.6

- **Fixed: an empty Home, Members and guild history for guild members** (not the guild master). Forever hands them the guild list as a secret value; the addon now reads the classic roster instead and skips what it cannot read.
- Hardened against secret values and protected calls everywhere: officer check, who is online, inspect, invites, talents, recipes, bags, chat sends. A hidden value is "unknown", never an error or a wrong yes.

## 0.5.4

- When the game blocks an action of the addon, the chat says so and `/lm informe` lists which action, when and with which version. Copy that text to whoever helps.

## 0.5.3

- **The addon is now called Forever Guild** (it was LevelMates, then Guild Companion for a day). `/foreverguild` opens it; `/lm` and `/guildcompanion` still work. Nothing is lost when updating.

## 0.5.2

- **LevelMates is now Guild Companion.** The new name shows in the addon list, the book, chat and Discord lines; `/guildcompanion` opens it too. Its folder and saved data keep the old name, so updating loses nothing, and old and new versions still talk to each other.

## 0.5.1

- **Talent viewer fixed**: every talent now sits in its own branch (on Forever a talent belongs to several groups, and most ended up nowhere). Trees shared by 0.5.0 are dropped and asked for again.
- **View build** in a member's menu (Guild > Members), for any class.
- `/lm talentos` says what LevelMates reads of your tree and build.

## 0.5.0

- **Fixed: "LevelMates has been blocked from an action"** when changing talents. The build code is now made from the talent API; the game's talent window is never asked.
- **Talent viewer** (View build, on cards and the Class tab): a guildmate's build drawn on their class tree, as the game's window: a panel per branch with its points, talents on a grid with the game's own art (full, partial, open, locked), arrows, spell tooltips. Each player shares their class tree once a week; a missing tree is asked for. The game's link is still one click away.
- **Class tab**: branch names (Arms, Fury…) where Forever only says "Tree 1".
- **Guild firsts**: the first to reach level 10, 20… 60 and 300 in each profession, by the server's clock; the same second is shared. Listed in Journal > Achievements.
- **Inspect**: the Gear window of your target or a group member, even without LevelMates. The window says how old its data is and where it came from (shared, inspected), in orange after three days.
- **Gear window**: out of sight, the class crest instead of an empty model (Forever cannot dress a model by race). Items with a random suffix ("of the Bear") show their right name and stats.
- **Market**: bound and quest items can no longer be offered.
- **Recipes**: a crafter's recipes by kind, level and name, with headings; "Tradable only"; "Who else crafts it?". Wrong recipe data cleans itself (professions someone no longer has, ranks a level can't have, a window that was not yours).

## 0.4.0

- **A tag for a Discord bot** (Options > Share, off by default): Discord lines start with [LM1 ...] so a bot can keep a sign-up board; format in docs/discord-tag.md. Now groups announced in Discord post their joins, leaves and withdrawal too.
- **Groups, one idea for everything**: a group is what (a dungeon, a raid, a battleground, world PvP or anything you name), when (**Now** or a day and hour), its size and places per role. Looking for people now and planning for later look the same, with the same cards: five places as slots, bigger groups as counters per role.
- **The Groups section** (was Dungeons): Now, today and tomorrow, later this week and the chat's group ads, beside the **Create a group** form; and the **Catalogue** of dungeons, raids and PvP.
- **Raids and PvP**: Molten Core, Onyxia, Zul'Gurub, Blackwing Lair, Ahn'Qiraj, Naxxramas or a raid with your own name (10, 20 or 40, with the places per role the leader sets); Warsong Gulch, Arathi Basin, Alterac Valley and world PvP; or "Other" with any name.
- **An activity's panel**, rebuilt: its groups as cards, my run's places to manage, guildmates of its level, chat ads, and "Create a group here".
- **Home** shows the groups: Now first, yours included, then the next ones.
- **The book as a dashboard**: a wider book (900); **Home** shows four numbers (guild level, online, your item level, the weekly challenge), the message of the day, your character (XP with rested, gear in miniature, role, points of the week), what is happening now, the next two runs with their five slots, quest posts, who is where and today on the wall. Each box says what to do when empty.
- **Pills** by the title: guildmates online (a click opens Guildmates), Discord linked, how many still run 0.3.
- **"Are you sure?"** before cancelling a run, withdrawing a quest post, deleting a goal, removing a wish or an offer, or taking someone out of your run.
- **Runs** (Groups): today's and tomorrow's runs as cards with their slots and buttons, the rest of the week below, and a **Create a run** form beside them.
- **Notices tray**: the last notices with Go to their tab; the minimap button counts the unread (Shift+click opens them); a strip under the minimap shows the newest for 10 seconds, after combat.
- **Level bar** (off by default, `/lm barra`): XP per hour, time to level, time in the level, kills. **Banner** when you level up.
- What a click did shows **at the foot of the book** while it is open (6 seconds, a click closes it); notices and links still go to chat.
- **Armory**: your gear is shared (with its switch); a guildmate's card shows their item level, counted right, and a Gear window with their paper doll and model; cards show builds of every class.
- **Members** (Guild tab): the whole guild with shared notes, the history of joins, departures and promotions, the alts of each member and the race to 60; the officers' own message of the day at the top of Home.
- **Bank** (Guild tab): whoever opens the guild bank shares what is in it.
- **Recipes**: yours are read from your own profession window and shared; search an item on the Professions tab to see who crafts it and ask them; browse someone's recipes; item tooltips name crafters; a hint when a rank is full and it is time to train.
- **Quest board**: Alt+click a quest in your log to look for people for it; guildmates say "Me too"; a Quests view with filters, and a notice when someone looks for a quest you have. Together lists group quests in common.
- **Map**: pins on continents too, the same size at any zoom, bundled when crowded, a click to route there, fresh positions when the map opens, old pins gone after five minutes; optional names on the pins.
- **Runs**: meetups have five slots (1 tank, 1 healer, 3 damage) and a leader who keeps the official line-up; late joins for a full role wait, the leader adds or removes by hand, and **Invite all** invites the run.
- **My role** (tank, healer, damage), shared; guessed from the class when unset.
- **Together**: groups you could make right now from who is online, by level and role.
- **Discord**: runs announced in the guild's Discord channel through the game's own guild link, from clicks only (each player needs their Discord account linked; otherwise "Copy for Discord").
- **New sync.** Meetups and who joins them, the guild wall, class questions and market offers are kept by everyone and handed to whoever logs in later, even when their author is offline. Removed things stay removed.
- What you do inside a dungeon (cancelling a meetup, a wall entry) goes out when you leave instead of being lost; help requests and groups go first.
- The book redraws at most twice a second, and only when something really changed.
- Characters with a surname ("Name Surname") are recognised as themselves: your own card, ads and meetups.
- Achievements count your real journal; long Mates and calendar lists have pages.
- `/lm debug` and `/lm informe` show the message queue, the records kept and guildmates still on an old version.
- **Clean cut:** 0.4.0 and 0.3.x no longer see each other. Guildmates on 0.3.x get the game's "newer version" notice, and their card says so.

## 0.3.2

- **Quiet mode** (Options > Notices): only help requests, groups and goals; the other notices, the screen messages and the sound go off, and come back as they were.
- Bars grow smoothly when their value changes.
- **Route** (card, right-click menu, rare sightings): the pin is followed on screen and the chat says where it points, or why the map does not allow it.
- The small windows (card, dungeon panel, wishes, goals, groups, meetups, Discord) are pages of the book too, written in ink.

## 0.3.1

- Home: an icon for every kind of row; the Guild tab and the challenge achievement show your faction's banner.
- The group XP window can be minimised or closed (`/lm xp` brings it back).
- Guild points: the week turns at the realm's Monday midnight; points belong to each guild (a new guild starts from zero); nothing is sent while sharing is off; helps count at most twice a day per person asking.
- **Dungeon panel**: a click on a dungeon card opens its panel next to the book: the guild's groups with who joined and their role, ads from chat, meetups, guildmates of its levels online, with buttons to join, leave, whisper, invite, look for a group or set up a meetup. Right-click keeps the quick menu.
- **Options in three pages**: General, Share and Notices.
- Inviting says so at once in chat (the server can take a few seconds to deliver it).
- **Achievements**: twenty personal milestones with the game's icons (levels, dungeons with guildmates, helps, gifts, meetups, quests, a weekly challenge, and one for the cemetery's regulars). Earned ones go to the guild wall and show on your card; the Journal tab lists them all with their progress. Counted from your journal too, so you do not start from zero.
- `/lm informe` opens a report to copy when something goes wrong: versions, messages, guildmates seen and LevelMates' last errors. Nothing is sent.

## 0.3.0

- **The guild book**: LevelMates looks like the game's spellbook: the game's own frame with a round portrait, icon tabs at the top, a parchment page with the game's decorative letters, ribbon and divider, section bands with counts, and dark ink on the page.
- **Five tabs instead of nine**: Home, Guildmates, Dungeons, Guild (with Wall, Goals, Market, Professions, Class and, for officers, Recruit) and Journal. Old commands (`/lm metas`, `/lm oficios`…) still open their page.
- **Home**: the board opens on what to do now: the guild level and the weekly challenge, help requests, open groups and today's meetups, guildmates near your level or in your zone, gifts on your wishlist, spells at your trainer, this week's top three, and an invite to copy when nobody is around yet.
- **Guild progress**: what you do (levels, dungeons with guildmates, quests, helps, gifts, meetups) adds points; the guild levels up together, a weekly challenge rotates, and the top three of the week are shown (never who is last). Option "Share my guild points".
- **Ask for help** never fails in silence: a confirmation when it goes out, and the reason when it cannot (no guild, not now).
- `/lm sim puntos` tries the guild progress alone.
- `/lm tinta 1-5` sets how dark the text on the page is, live.

## 0.2.0

- **Class tab**: talent builds of guildmates of your class (points per branch and level), with "View build", which puts its link in your chat (only you see it) to open in the game's build viewer; a macro library for each class, written for LevelMates with spell names in your language, created with a click; and macros guildmates share ("Share macro", up to 5).
- **Guildmate card**: click a name on the board to see their class, level, zone, build, professions, wishes and giveaways, personal goal, latest on the wall and meetups, with Whisper, Invite, Waypoint and View build.
- **Chat ads on the dungeon cards**: group ads posted in Trade, General and other public channels ("LFM DM need heal", "busco grupo minas") are counted on their dungeon's card ("2 looking · 3 in chat"), shown in its tooltip and can be whispered from its menu. Only read on your computer; option "Read group ads from chat".
- **Group XP bars**: while grouped with guildmates, a small window shows everyone's XP in the level (and rested XP when they share it).
- **Quests they lack**: in a group, a guildmate's card lists your quests they do not have (when they share their quests), with a Share button.
- **Trainer reminder**: leveling up tells you which spells are waiting at your class trainer (known from your last visit); before any visit, a reminder on even levels.
- **Cemetery**: your deaths go to the guild wall (level and zone, nothing from combat), and the wall has a Cemetery button with the week's deaths.
- **Ask your class**: a question to guildmates of your class from the Class tab; they get a notice with [Answer], which opens a whisper. The last day's questions are listed on the tab.
- **Alts**: your other characters in the same guild are shared, shown on your card and in the board tooltip; `/lm alts` shows all your characters there with level and professions.
- **Meetup calendar**: on the Dungeons tab, "Calendar" lists the next 7 days of meetups by day; click to join, leave or cancel.
- **Inactive members** (officers): on the Recruit tab, members away for 14 or 30 days with level, rank, last login and join date (noted by LevelMates from the day it first sees them). It only informs.
- **Guild market**: in the Wishes tab, "Offer" puts an item up for free or for a price in gold; the price shows with the game's coins, and "I'll buy it" tells the seller. Payment and handing over are by trade or mail: the addon never touches gold.
- **Window style**: LevelMates' windows use the game's own frame with a warm brown panel, the character sheet's stripes and plaques, and dungeon cards with the whole picture; `/lm options` has a Classic style too.
- The window is a little wider, for nine tabs.
- `/lm clase` opens the Class tab; `/lm alts` opens your own card; `/lm sim clase`, `/lm sim xp` and `/lm sim muertes` try them alone.

## 0.1.2

- Language option: automatic (the game's), English or Spanish, whatever the game client's language; a change offers to reload the interface.
- Dungeon cards use only the game's own art: Forever's loading screens for Hall of Thanes (Old Ironforge) and Ruins of Lordaeron, the Scarlet Halls screen for the Library. No other addon's files are used.

## 0.1.1

- Published on CurseForge too.

## 0.1.0

First release. English and Spanish.

### Guildmates
- Board of guildmates online with LevelMates: class icon, level, zone, group state, optional XP per hour; sort by level or zone, a "near my level" filter, a name search; right-click to invite, whisper or set a waypoint. Classic tabs under the window, a minimap button and a key binding.
- Leveling partner: guildmates within 3 levels who are also looking go to the top.
- Quest matching when you accept a quest (with Questie: who could pick it up); progress on shared quests while grouped, in the guildmate's tooltip.
- Guildmates who share their position on the world map; the busiest zone next to the heading.
- Rested XP next to the heading, with a notice at the maximum; opt-in sharing.

### Dungeons
- Dungeons tab with a card and artwork for each of the 14 dungeons, highlighted when it fits your level.
- Group ads (dungeon, roles, note; 20 minutes), joining a group from its card with a role, the poster's notices and invites.
- Meetups: a day and time, joined with a role, a reminder 15 minutes before.

### Goals and progress
- Guild goals set by officers (everyone to a level, a dungeon together, counters) with live progress and who is missing; personal goals.
- A private journal of your leveling, with your pace and a rough time to 60.
- A guild wall with the last 7 days: level-ups, dungeons with guildmates, rare loot, goals.

### Items and professions
- Wishlist and giveaways, matched both ways, with reservations and "wanted by / given away by" on item tooltips.
- Professions tab grouped by profession, with icons and rank bars.

### Help and notices
- Help requests with a waypoint and "On my way"; a panic key.
- Rare sightings with a [Waypoint] link; [Congratulate] on guildmates' level-ups; a newer-version notice; important notices also on screen.
- Copy for Discord: any tab as ready-to-paste Discord text.

### Officers
- Recruit tab: three shared templates with placeholders, posted to channel 2 or 1 with a click, a 10-minute wait shared by officers, an optional reminder.

### Under the hood
- Guild addon messages only, with a hidden temporary channel as fallback; small, validated, rate-limited, and nothing from combat. Every option to share has its own switch; position, quests, XP per hour and rested XP are off by default.
- `/lm sim` and its variants show fake guildmates, locally, to try everything alone.

