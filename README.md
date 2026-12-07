# Forever Guild

(Formerly LevelMates, then Forever Guild. The folder and saved data keep that name, so updating loses nothing.)

A guild companion for leveling together in World of Warcraft: Forever. See which guildmates are online and where, find dungeon groups, set guild goals, share wishlists and professions, and keep up with what happens in the guild.

Everyone who wants to appear needs the addon. English and Spanish: the game's language, or the one you choose in `/lm options`.

## What it does

The board opens on **Home**, a dashboard: the guild level, who is online, your item level and this week's challenge; the message of the day; your character (XP, gear, role, points); what is happening now (help, groups, gifts you wish for, spells at your trainer); the next runs with their slots; quest posts; who is where; and today on the wall. Pills by the title show who is online, a linked Discord and old versions; what a click did shows at the foot of the book, and removing things asks "Are you sure?" first. Five tabs: Home, Guildmates, Dungeons, Guild (Wall, Goals, Market, Professions, Class, Recruit) and Journal, in the look of the game's spellbook.

### Guild progress
- What you do adds points: levels, dungeons with guildmates, quests, helps, gifts and meetups. Everyone's points make the **guild level**; a **weekly challenge** rotates ("25 dungeons in a group"), and the **top three** of the week in levels, dungeons and helps are shown, never who is last.

### Guildmates
- **Board** (`/lm`, the minimap button or a key under Key Bindings → Forever Guild): guildmates online with LevelMates, with class, level, zone and group state. Sort by level or zone, filter to players near your level, and right-click a row to invite, whisper or set a waypoint. The busiest zone is shown next to the heading.
- **Leveling partner**: tick "Looking for a partner" and guildmates within 3 levels who also ticked it appear at the top.
- **Quest matching**: when you accept a quest, you are told which guildmate on your map has it too (with Questie: who could pick it up). Grouped with guildmates, their progress on the quests you share shows when you hover their name.
- **Guild map**: guildmates who share their position appear on the world map as a circle in their class colour with the class icon inside and their name above, on their zone and on the continent, the same size at any zoom; four or more together become one pin with a count, and a click sets a route to them. Opening the map asks for fresh positions; pins older than five minutes go.
- **Quest board**: Alt+click a quest in your log (or "Search for a quest" on the Groups tab) and the guild sees you are looking for people for it, with your objectives, for two hours or until you turn it in. Guildmates say "Me too", whisper or invite; the Quests view filters by zone, level or group quests, and you are told when someone looks for a quest you have. Together also lists the group quests you share with guildmates online.
- **Rested XP** next to the heading, with a notice at the maximum.
- **Group XP bars**: grouped with guildmates, a small window shows everyone's XP in the level.
- **Trainer reminder**: leveling up tells you which spells wait at your class trainer.
- **Alts**: your other characters in the same guild show on your card and in the board tooltip; `/lm alts` shows yours.
- **Guildmate card**: click a name to see everything about them in one place (alts, build, professions, wishes and giveaways, goal, wall, meetups), with Whisper, Invite, Waypoint and View build. In a group it lists your quests they lack, with a Share button. It shows their **item level** (counted right, over 17 slots) and their build whatever their class, and **Gear** opens their paper doll with the model dressed in it.

### Groups
- **Groups**: a group is what (dungeon, raid, battleground, world PvP or anything you name), when (Now or a day and hour), its size and places per role. The Groups section shows Now, today and tomorrow, later this week and chat ads beside the **Create a group** form; the **Catalogue** has every dungeon, raid and battleground, and a click opens its panel with its groups, guildmates of its level and "Create a group here".
- **Dungeon cards** (Catalogue): a card with artwork for each of the 31 dungeons (Forever's nine new ones and the classic ones up to 60), in pages that open on your level, highlighted when it fits your level, with how many are looking for a group. Click a card to join a group ("Join Mario as healer"), whisper, invite, look for a group there, or set up a **meetup** ("Saturday 21:00", with a reminder 15 minutes before). Cards also count group ads read from Trade, General and other public channels ("2 looking · 3 in chat"), which you can whisper from the card. **Runs** shows today's and tomorrow's runs as cards with their five slots and buttons (Join a free role, Leave, Invite all, Cancel), the rest of the week below, and a **Create a run** form beside them.
- **Runs**: a meetup has five slots (1 tank, 1 healer, 3 damage). The leader holds one and keeps the official line-up: a late join for a full role waits, the leader can add someone by hand or take them out, and **Invite all** invites everyone in it. The card shows "21:00 · 3/5".
- **My role**: tank, healer or damage, shared with the guild (on the Groups tab and in Options); without one, your class decides (shown with ?).
- **Together**: groups you could make right now from who is online, their levels and roles; one click makes it a run or invites everyone.
- **Discord**: tick "Announce in the guild's Discord" when you make a run, and its line goes to your guild's Discord channel through the game's own guild link; joining, leaving and cancelling post their own line. The guild master links the channel (Guild > Settings > Guild Control > Discord, with "separate chat"), and each player links their Discord account (Options > Social). Otherwise, "Copy for Discord".

### Class
- **Class tab**: guild talent builds of your class (points per branch and level) with "View build", which puts the build's link in your chat (only you see it) to open it in the game's own viewer; a macro library for each class with spell names in your language, created with a click; and macros your guildmates share with "Share macro". **Ask my class** sends a question to guildmates of your class, answered by whisper.

### Goals and progress
- **Goals tab**: officers set guild goals (everyone to a level, a dungeon together, a counter of levels, quests or dungeons) with live progress and who is missing. Anyone can set a personal goal.
- **Journal tab**: a private record of your leveling (levels with the time each took, quests, dungeons, groups, good items, professions, deaths) and your pace with a rough time to 60. Nothing in the journal is sent to anyone.
- **Wall tab**: the last 7 days in the guild: level-ups, dungeons with guildmates, rare loot, goals reached, deaths (a Cemetery button shows only those). What you missed arrives when you log in.

### Items and professions
Optional NeedRoll wishlist source: `/lm wishsource needroll` reads and shares the first ten items of its current list without importing an editable copy. [Opt-in, compatibility and limits](docs/needroll-wishlist-source.md).

- **Wishes tab**: up to 10 items you want, added with Shift+click, and up to 10 you give away. Wishes and giveaways are matched both ways ("Ana gives away [Sword], which is on your list"), a giveaway can be reserved, offers can also have a price in gold ("I'll buy it" tells the seller; you pay by trade or mail), and item tooltips say who wants or gives an item. Looting something a guildmate wants tells you who to pass it to.
- **Professions tab**: who has each profession and at what rank, grouped by profession, with a hint when someone should visit the trainer. Your recipes are read when you open your own profession window and shared (with "Share professions"); search an item by name, number or link to see **who crafts it**, ask them with a whisper, or browse someone's recipes. Item tooltips say who in the guild crafts the item.

- **Members** (Guild tab): everyone in the guild, with or without LevelMates, with rank, level, last seen and a **shared note** (your own; officers can write anyone's). Views: the **history** of joins, departures and promotions as your client saw them, the **alts** of each member, and the **race to 60** (first of the guild and first of each class, when seen live). Officers can set the guild's own **message of the day**, shown at the top of Home.
- **Bank** (Guild tab): whoever opens the guild bank shares what they see when they close it, so everyone can search it (Options: "Share the guild bank when I open it").

### Help and notices
- **Ask for help** with an elite: guildmates get a notice and a waypoint, and an "On my way" button. A **panic key** (Key Bindings → Forever Guild, or `/lm panico`) asks at once.
- **Rare sightings**: a rare you see is announced to guildmates in that zone, with a [Waypoint] link. Every route (from a card, the right-click menu or a sighting) is followed on screen and said in chat.
- **Notices** for what matters, also in the middle of the screen; a [Congratulate] link when a guildmate levels up; a notice when a guildmate runs a newer LevelMates. **Quiet mode** (Options > Notices) keeps only help requests, groups and goals.
- **Notices tray**: the last notices (two hours, 30 at most), each with Go to its tab; the minimap button counts the unread and Shift+click opens them (`/lm avisos`). A strip under the minimap shows the newest for 10 seconds (after combat, not during; quiet mode turns it off).
- **Level bar** (`/lm bar` or Options): XP with rested, XP per hour, time to level, time in the level and kills. **Level-up banner**: the new level, how long it took, your XP per hour and your place in the guild.
- **Copy for Discord**: the "Discord" button puts the current tab into a box as ready-to-paste Discord text. Nothing is sent anywhere.

Raid loot/points reports: `/lm raidexport` lists retained raid IDs; `/lm raidexport <ID> csv` opens a detailed local export. [Formats and completeness limits](docs/postraid-export.md).

**EPGP** (Guild > Loot > Rules, choose EPGP): EP from boss and attendance points, GP for items (a formula by item level, quality and slot, or an officer's special price; off-spec pays a percent), priority PR = EP ÷ (GP + base GP). Officers apply the weekly decay from a reminder on reset day (the reset day is set on the Rules page, Wednesday by default; the hour is fixed at 07:00 UTC, EU's reset). A decay applies to everything written before that week's reset, even if the officer clicks later. The EPGP book is separate from DKP. In EPGP mode, officers and raiders need this version: older versions do not see the EPGP loot card. Mixed versions: during an EPGP raid, an officer or raid leader on an older version still writes DKP (boss points, and their loot sessions charge DKP), so everyone in the raid should update. Known limit: a guildmate who installs the addon or joins late receives at most the newest 5000 entries of each book (DKP and EPGP alike); with long histories their balances can differ until a fix lands.

**DKP variants** (Guild > Loot > Rules, choose DKP; officers): how items go (a sealed bid, or a fixed price from the EPGP price table, won by the most points, a roll among those who can pay, or the master; off-spec pays a percent), zero-sum (what the winner pays is shared among the others present, everyone present, or those who asked and did not get it; undone with the award) and a weekly decay (a percent of every positive balance, one adjustment per person, applied by an officer from a reminder on EPGP's reset day). Every option has a default: a sealed bid, no zero-sum, no decay. The DKP decay cuts the balances as they are when the officer applies it (unlike EPGP, whose decay sits at the week's reset), so its reminder waits five minutes after login and until the ledger has caught up. A share that cannot be taken back (its receiver already spent it) is named in one line, to be adjusted by hand or retried later with "Refund this entry" on the spend. Mixed versions: at a fixed price the whole raid needs this version (older versions do not see the loot card); an officer or master looter on an older version runs a sealed bid without zero-sum and does not see fixed-price cards; older versions show the right balances, but an officer on an older version who cancels a shared award gives back its cost and not the shares (cancel it from this version). Known limit: zero-sum adds about one entry per present player per paid item, so long histories reach the 5000-entry catch-up limit sooner.

### War list
- **Guild > War**: who kills the guild, and the guilds you are at war with. **Killers**: anyone adds a player who killed them; each victim keeps their own record and the guild sees them summed ("killed the guild 5 times", and whom). Whoever added it removes their own; officers remove any. **Guilds at war**: only the guild master and officers declare and end them, and any member of that guild counts. **My list** keeps your own, on this account only, never sent.
- **When a player kills you** outside battlegrounds and arenas, a box asks where to add them (your list, the guild's, or no) with an optional note; a killer already on the guild's list just counts one more death (only while "My deaths on the wall" is on; see Privacy). By hand: `/lm guerra apuntar [hermandad] [name][, note]` (your target, your last killer or a name) and `/lm guerra quitar <name>`.
- **When one is near** (nameplate, target or mouse-over): a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy (each with its switch, Options > Notices > War list). The guild hears where they were seen (with a [Waypoint] link only when whoever saw them has "Share my position" on): one sighting per enemy every 5 minutes, at most 5 of yours every 30 seconds, one per guild at war and zone every 5 minutes for its members who are not listed themselves, none from instances, never from your own list.
- **Bounties** (Guild > War > Bounties): the guild master and officers put a price on a listed killer's head or on a guild at war (any member counts): gold and/or DKP, once or for each head (a daily cap per hunter), ending in 1 day to 4 weeks or with no date. Everyone online gets a **wanted poster** (Options > Notices > "Show wanted posters" turns that off; the tab always opens it). Kill one while they are your target and you were fighting in the last 10 seconds and you are offered **Claim bounty** (also from the tab for 15 minutes); an officer accepts or rejects it (a claim accepted by the hunter himself, when he is an officer, shows as "self-approved"). Accepted DKP goes to the loot book once; accepted gold is owed until an officer marks it paid (the addon never moves gold). Officers announce a bounty or a claimed head in guild chat or in the guild's Discord channel with a click ([bot format](docs/discord-tag.md)). The tab also lists the claims, the gold owed and the hunters (heads this week and in all).

### Officers
- **Recruit tab** (officers and guild master only): three shared templates with placeholders (`{guild}`, `{online}`, `{level}`), posted to channel 2 (Trade) or 1 (General) with a click, a 10-minute wait shared by all officers, and an optional reminder that offers a one-click Post. **Guild chat notice**: an officer can have the guild's Information text, the message of the day, both or their own text said in guild chat by itself every 30 to 240 minutes (off by default, one officer sends it, never in combat or instances). **Inactive** lists members away for 14 or 30 days, with rank, last login and join date (noted from the day LevelMates first sees them).

Raid preparation: **Options → Raid readiness → Open editor** (or `/lm raidready config`) edits private reminders or publishes officer/current-raid-leader requirements for everyone, a class or a role. `/lm raidready <raid ID>` combines applicable minimums and personal extras in a local inventory/access/lockout report. [Setup, API limits and verification](docs/raid-readiness.md).

Publishing raid requirements shares the configured item IDs/counts, activity, audience and author with the guild. Readiness reports keep carried counts, personal extras, access declarations and lockout data local.

## Privacy

Everything goes only to your own guild, as addon messages. In `/lm options` you can turn each part off.

- **Always** (while "Appear on the board" is on): your level, zone, class and group state.
- **On by default**, with a switch to stop: your guild points (counts of levels, dungeons, quests, helps, gifts and meetups); your other characters in the same guild (alts); your professions, ranks and recipes; your XP percent, only while grouped with a guildmate; your deaths (level and zone) on the wall; your talent build (points per branch, level and the build code); your level-ups, dungeons with guildmates, rare loot and personal goal on the guild wall; your position on the world map (and in rare sightings), turned on once for everyone in 0.7.2 (Options > Share > "Share my position" turns it off); your quests (quest matching and progress), XP per hour and rested XP (turned on once for everyone in 0.7.3).
- **Only when you use them**: the questions you ask your class, the macros you share, your wishes, giveaways, personal goal, dungeon ads, meetups and the groups you join, the role you pick (tank, healer, damage), the quests you post on the quest board (title, level, zone and your objectives), the notes you write, what you see in the guild bank when you open it, and your gear with your race (each with its switch).
- **The war list**: the killers you add to the guild's list (name, class, guild, how many times they killed you, the zone and your note) go to the guild; while "Appear on the board" is on, so do your sightings of an enemy on the guild's lists (their name, the zone and, only with "Share my position" on, your position); your own list never leaves your computer. To know who killed you, LevelMates reads the game's death recap once, half a second after you die: never in battlegrounds or arenas, never during a fight, never for anything else. It is the one written exception to "no combat data" (Options > Notices > "Ask about my killer" turns the question off). A killer already on the guild's list counts one more death on your record by itself only while Options > Share > "My deaths on the wall" is on; with it off nothing goes to the guild: you get a chat line ("X killed you again") and your own list counts the death if they are on it.
- **Bounties**: a claim tells the guild the enemy you killed, the zone and when. To offer it, LevelMates only looks at whether your target is dead and whether you were in combat (the game's basic unit state, never the combat log), while your target is an enemy with a bounty; the officer who accepts it is the proof. Officers' bounties and decisions (who was paid, what is owed) are seen by the whole guild.

What the whole guild sees (your meetups and the ones you join, your wall entries, the questions you ask your class, your market offers) is kept by guildmates and handed to whoever logs in later, even while you are offline, until it expires (a meetup after its hour, the wall after a week, a question after a day). Removing one removes it everywhere.

Guildmates on LevelMates 0.3 and 0.4 do not see each other: everyone needs 0.4 or newer.

Turning "Appear on the board" off stops everything: you send nothing and see nobody. The journal never leaves your computer. Group ads in public chat are only read, on your computer, and can be turned off.

## Policy

Addon messages only, to your own guild. No combat data, ever, with one written exception: after you die, the game's death recap is read once to offer adding your killer to the war list, and a bounty claim looks only at whether your target is dead and you were in combat (see Privacy). Inviting, whispering, chatting, posting to public channels and to the guild's Discord channel happen only when you click, never on their own. Messages are small, validated and rate-limited, and nothing is sent while the game restricts addon chat.

## The book

- One window, the guild book: parchment pages, tabs across the top, the game's own sounds on open, close and tab. Drag it anywhere; the mouse wheel turns the pages of the long lists.
- Column headers sort where sorting makes sense (Guildmates by level or zone; Members by name, level, rank or last seen), with the game's own arrow on the sorted column. Buttons that choose a view or a filter open a dropdown with the current choice marked.
- Every list row carries a picture: the class for a guildmate, the item for a wish or a drop, the kind of entry on the wall, the journal and the goals.
- Options > The book: size (slider, or the −/+ by the close button), how dark the text is, and "Reset position" if the book was dragged off a now-smaller screen. The minimap button follows square minimaps too.
- Screenshots: on the CurseForge page.

## Install

Copy the `LevelMates` folder into `Interface/AddOns` of your WoW Forever install and restart the game.

## Commands

`/lm` (board), `/lm lfg`, `/lm diario`, `/lm metas`, `/lm deseos`, `/lm oficios`, `/lm clase`, `/lm alts`, `/lm muro`, `/lm reclutar`, `/lm guerra` (open a tab), `/lm guerra apuntar [hermandad] [name][, note]`, `/lm guerra quitar <name>` (the war list), `/lm help <text>` (ask for help), `/lm cancel`, `/lm panico`, `/lm avisos` (notices), `/lm bar` (level bar), `/lm options`, `/lm debug`.

To try it alone (fake guildmates, local only, nothing is sent): `/lm sim`, and `/lm sim help`, `lfg`, `pal`, `rested`, `diario`, `metas`, `deseos`, `oficios`, `nivel`, `muro`, `mercadillo`, `quedada`, `raro`, `clase`, `xp`, `muertes`, `puntos`; `/lm sim off` clears them.

Made by Diego (Japy01) with the help of AI (Claude, by Anthropic).

License: MIT.

---

# Forever Guild (es)

Un compañero de hermandad para subir de nivel juntos en World of Warcraft: Forever. Ve qué hermanos están conectados y dónde, encuentra grupo para mazmorras, marca metas de hermandad, comparte listas de deseos y profesiones, y entérate de lo que pasa en la hermandad.

Todos los que quieran salir necesitan el addon. En español e inglés: el idioma del juego, o el que elijas en `/lm opciones`.

## Qué hace

El tablón se abre en **Inicio**, un panel: el nivel de la hermandad, los conectados, tu nivel de objeto y el reto de la semana; el mensaje del día; tu personaje (XP, equipo, rol, puntos); lo que pasa ahora (ayudas, grupos, regalos que deseas, hechizos en tu entrenador); las próximas partidas con sus plazas; las misiones anunciadas; quién está dónde; y lo de hoy en el muro. Junto al título, píldoras con los conectados, Discord enlazado y versiones antiguas; lo que hace un clic sale al pie del libro, y quitar cosas pregunta "¿Seguro?" antes. Cinco pestañas: Inicio, Hermanos, Mazmorras, Hermandad (Muro, Metas, Mercadillo, Oficios, Clase, Reclutar) y Diario, con el aspecto del libro de hechizos del juego.

### Progreso de la hermandad
- Lo que haces suma puntos: niveles, mazmorras con hermanos, misiones, ayudas, regalos y quedadas. Los puntos de todos hacen el **nivel de la hermandad**; un **reto semanal** va rotando ("25 mazmorras en grupo") y salen los **tres mejores** de la semana en niveles, mazmorras y ayudas, nunca quién va último.

### Hermanos
- **Tablón** (`/lm`, el botón del minimapa o una tecla en Atajos de teclado → Forever Guild): los hermanos conectados con LevelMates, con clase, nivel, zona y si están en grupo. Ordena por nivel o zona, filtra a los de tu nivel y haz clic derecho en una fila para invitar, susurrar o poner un punto de ruta. Junto al título sale la zona con más hermanos.
- **Compañero de subida**: marca "Busco compañero" y los hermanos a 3 niveles o menos que también lo marcan salen arriba.
- **Misiones**: al aceptar una misión te dice qué hermano de tu mapa también la tiene (con Questie, quién podría cogerla). En grupo con hermanos, su progreso en las misiones que compartís sale al pasar el ratón por su nombre.
- **Mapa de la hermandad**: los hermanos que comparten su posición salen en el mapa del mundo como un círculo del color de su clase con el icono de la clase dentro y su nombre encima, en su zona y en el del continente, del mismo tamaño con cualquier zoom; cuatro o más juntos se ven como un solo marcador con el número, y un clic pone la ruta hacia ellos. Al abrir el mapa se piden posiciones frescas; los marcadores de más de cinco minutos desaparecen.
- **Tablón de misiones**: Alt+clic en una misión de tu registro (o "Buscar para una misión" en la pestaña Grupos) y la hermandad ve que buscas gente para ella, con tus objetivos, durante dos horas o hasta que la entregues. Los compañeros dicen "Yo también", susurran o invitan; la vista Misiones filtra por zona, nivel o misiones de grupo, y te avisa si alguien busca gente para una misión que tienes. Juntos muestra además las misiones de grupo que compartes con compañeros conectados.
- **XP descansada** junto al título, con aviso al llegar al máximo.
- **Barras de XP del grupo**: en grupo con hermanos, una ventanita muestra la XP de todos en el nivel.
- **Recordatorio de entrenador**: al subir de nivel te dice qué hechizos te esperan en tu entrenador de clase.
- **Alts**: tus otros personajes de la misma hermandad salen en tu ficha y en el tooltip del tablón; `/lm alts` muestra los tuyos.
- **Ficha de hermano**: clic en un nombre para ver todo lo suyo en un sitio (alts, build, oficios, deseos y regalos, meta, muro, quedadas), con Susurrar, Invitar, Punto de ruta y Ver build. En grupo lista tus misiones que le faltan, con un botón Compartir. Muestra su **nivel de objeto** (bien contado, sobre 17 huecos) y su build sea de la clase que sea, y **Equipo** abre su muñeco con el modelo vestido.

### Grupos
- **Grupos**: un grupo es qué (mazmorra, banda, campo de batalla, JcJ de mundo o lo que escribas), cuándo (Ahora o un día y hora), su tamaño y sus plazas por rol. La sección Grupos muestra Ahora, hoy y mañana, más adelante esta semana y los anuncios del chat junto al formulario **Crear grupo**; el **Catálogo** tiene cada mazmorra, banda y campo de batalla, y un clic abre su panel con sus grupos, los hermanos de su nivel y "Crear grupo aquí".
- **Tarjetas de mazmorra** (Catálogo): una tarjeta con imagen para cada una de las 31 mazmorras (las nueve nuevas de Forever y las clásicas hasta 60), por páginas que se abren en la de tu nivel, resaltada si es de tu nivel, con cuántos buscan grupo. Clic en una tarjeta para apuntarte a un grupo ("Me apunto con Mario como sanador"), susurrar, invitar, buscar grupo ahí o crear una **quedada** ("sábado 21:00", con recordatorio 15 minutos antes). Las tarjetas cuentan también los anuncios de grupo de Comercio, General y otros canales públicos ("2 buscan · 3 en el chat"), y puedes susurrarles desde la tarjeta. **Partidas** muestra las de hoy y mañana en tarjetas con sus cinco plazas y botones (Unirme a un rol libre, Salir, Invitar a todos, Cancelar), el resto de la semana debajo, y al lado el formulario **Crear partida**.
- **Partidas**: una quedada tiene cinco plazas (1 tanque, 1 sanador, 3 daño). El líder ocupa una y lleva la lista oficial: quien llega tarde a un rol lleno queda en espera, el líder puede añadir a alguien a mano o quitarlo, e **Invitar a todos** invita a los de la partida. La tarjeta muestra "21:00 · 3/5".
- **Mi rol**: tanque, sanador o daño, compartido con la hermandad (en la pestaña Grupos y en Opciones); sin elegirlo, decide tu clase (con ?).
- **Juntos**: grupos que podríais hacer ahora con quien está conectado, por nivel y rol; un clic lo convierte en partida o invita a todos.
- **Discord**: marca "Anunciar en el Discord de la hermandad" al crear la partida y su línea va al canal de Discord de tu hermandad por el enlace del propio juego; apuntarse, salirse y cancelar publican su propia línea. El líder de la hermandad enlaza el canal (Hermandad > Ajustes > Control de hermandad > Discord, con "chat separado") y cada jugador vincula su cuenta de Discord (Opciones > Social). Si no, "Copiar para Discord".

### Clase
- **Pestaña Clase**: las builds de talentos de los hermanos de tu clase (puntos por rama y nivel) con "Ver build", que pone el enlace de la build en tu chat (solo lo ves tú) para abrirla en la ventana del propio juego; una biblioteca de macros por clase con los nombres de hechizo en tu idioma, que se crean con un clic; y las macros que comparten tus hermanos con "Compartir macro". **Preguntar a mi clase** manda una pregunta a los hermanos de tu clase, que te responden por susurro.

### Metas y progreso
- **Pestaña Metas**: los oficiales marcan metas de hermandad (todos a un nivel, una mazmorra juntos, un contador de niveles, misiones o mazmorras) con el progreso en directo y quién falta. Cualquiera puede ponerse una meta personal.
- **Pestaña Diario**: un registro privado de tu subida (niveles con lo que tardaste en cada uno, misiones, mazmorras, grupos, objetos buenos, profesiones, muertes) y tu ritmo con una estimación hasta 60. Nada del diario se envía a nadie.
- **Pestaña Muro**: los últimos 7 días de la hermandad: subidas de nivel, mazmorras con hermanos, botín raro, metas cumplidas, muertes (el botón Cementerio muestra solo esas). Lo que te perdiste llega al entrar.

### Objetos y profesiones
- **Pestaña Deseos**: hasta 10 objetos que quieres, añadidos con Mayús+clic, y hasta 10 que regalas. Deseos y regalos se cruzan en los dos sentidos ("Ana regala [Espada], que está en tu lista"), un regalo se puede reservar, también se puede ofrecer con precio en oro ("Lo compro" avisa al vendedor; el pago, por comercio o correo), y el tooltip de un objeto dice quién lo quiere o lo regala. Si te cae algo que quiere un hermano, te avisa para que se lo pases.
- **Pestaña Oficios**: quién tiene cada profesión y a qué nivel, agrupado por profesión, con un aviso cuando alguien debe ir al entrenador. Tus recetas se leen al abrir tu ventana de profesión y se comparten (con "Compartir profesiones"); busca un objeto por nombre, número o enlace para ver **quién lo fabrica**, pídeselo con un susurro o mira las recetas de alguien. El tooltip de un objeto dice quién lo fabrica en la hermandad.

- **Miembros** (pestaña Hermandad): toda la hermandad, con o sin LevelMates, con rango, nivel, última conexión y una **nota compartida** (la tuya; los oficiales pueden escribir la de cualquiera). Vistas: el **historial** de entradas, salidas y ascensos según lo vio tu cliente, los **alts** de cada uno y la **carrera al 60** (primero de la hermandad y primero de cada clase, si se vio en directo). Los oficiales pueden poner el **mensaje del día** de la hermandad, que sale arriba de Inicio.
- **Banco** (pestaña Hermandad): quien abre el banco de la hermandad comparte lo que ve al cerrarlo, para que todos puedan buscar en él (Opciones: "Compartir el banco de la hermandad al abrirlo").

### Ayuda y avisos
- **Pedir ayuda** con un élite: los hermanos reciben un aviso y un punto de ruta, y un botón "Voy". Un **botón de pánico** (Atajos de teclado → Forever Guild, o `/lm panico`) la pide al momento.
- **Avistamiento de raros**: un raro que ves se avisa a los hermanos de esa zona, con un enlace [Ruta].
- **Avisos** de lo importante, también en el centro de la pantalla; un enlace [Felicitar] cuando un hermano sube de nivel; aviso cuando un hermano tiene una versión más nueva de LevelMates.
- **Bandeja de avisos**: los últimos avisos (dos horas, 30 como mucho), cada uno con Ir a su pestaña; el botón del minimapa cuenta los no leídos y Mayús+clic los abre (`/lm avisos`). Una tira bajo el minimapa enseña el último 10 segundos (después del combate, no durante; el modo tranquilo la apaga).
- **Barra de nivel** (`/lm barra` u Opciones): XP con descanso, XP por hora, tiempo para subir, tiempo en el nivel y muertes. **Cartel al subir de nivel**: el nivel nuevo, lo que tardaste, tu XP por hora y tu puesto en la hermandad.
- **Copiar para Discord**: el botón "Discord" pone la pestaña actual en un cuadro como texto listo para pegar en Discord. No se envía nada a ningún sitio.

Informes de botín y puntos: `/lm raidexport` lista los IDs de banda conservados; `/lm raidexport <ID> csv` abre una exportación local detallada. [Formatos y límites](docs/postraid-export.md).

**EPGP** (Hermandad > Botín > Reglas, elige EPGP): EP por los puntos de jefe y asistencia, GP por los objetos (una fórmula por nivel de objeto, calidad y ranura, o el precio especial de un oficial; el secundario paga un porcentaje), prioridad PR = EP ÷ (GP + GP base). Los oficiales aplican la bajada semanal desde un aviso el día del reinicio (el día del reinicio se elige en la página de Reglas, miércoles por defecto; la hora es fija, las 07:00 UTC, el reinicio de EU). Una bajada se aplica a todo lo escrito antes del reinicio de esa semana, aunque el oficial pulse más tarde. El libro EPGP va aparte del DKP. En modo EPGP, oficiales y jugadores de la banda necesitan esta versión: las anteriores no ven la tarjeta de reparto EPGP. Versiones mezcladas: durante una banda EPGP, un oficial o jefe de banda con una versión anterior sigue escribiendo DKP (puntos de jefe, y sus sesiones de botín cobran DKP), así que toda la banda debería actualizar. Límite conocido: quien instala el addon o entra tarde recibe como máximo las 5000 entradas más nuevas de cada libro (DKP y EPGP por igual); con historiales largos sus saldos pueden diferir hasta que llegue un arreglo.

**Variantes de DKP** (Hermandad > Botín > Reglas, elige DKP; oficiales): cómo se reparte (puja secreta, o precio fijo con la tabla de precios de EPGP, que gana quien tiene más saldo, una tirada entre los que pueden pagar o el maestro; el secundario paga un porcentaje), suma cero (lo que paga el ganador se reparte entre los demás presentes, todos los presentes o los que lo pidieron y no se lo llevaron; se deshace con la asignación) y bajada semanal (un porcentaje de cada saldo positivo, un ajuste por persona, que aplica un oficial desde un aviso el día de reinicio de EPGP). Cada opción tiene un valor por defecto: puja secreta, sin suma cero, sin bajada. La bajada de DKP recorta los saldos tal como están cuando el oficial la aplica (a diferencia de EPGP, cuya bajada se fija en el reinicio de la semana), así que su aviso espera cinco minutos tras entrar y a que el libro esté al día. Una parte que no se puede devolver (quien la recibió ya la gastó) se nombra en una línea, para ajustarla a mano o reintentarla más tarde con «Devolver este apunte» sobre el gasto. Versiones mezcladas: a precio fijo toda la banda necesita esta versión (las anteriores no ven la tarjeta de reparto); un oficial o maestro despojador con una versión anterior hace una puja secreta sin suma cero y no ve las tarjetas de precio fijo; las versiones anteriores ven bien los saldos, pero un oficial con una versión anterior que cancela una asignación repartida devuelve el coste y no las partes (cancélala desde esta versión). Límite conocido: la suma cero añade más o menos un apunte por jugador presente por cada objeto pagado, así que los historiales largos llegan antes al límite de 5000 entradas al ponerse al día.

### Lista de guerra
- **Hermandad > Guerra**: quién mata a la hermandad y las hermandades con las que estáis en guerra. **Asesinos**: cualquiera apunta a un jugador que lo ha matado; cada víctima lleva su propio registro y la hermandad los ve sumados («ha matado 5 veces a la hermandad», y a quién). Quien lo apuntó quita el suyo; los oficiales quitan cualquiera. **Hermandades en guerra**: solo las declaran y retiran el maestro y los oficiales, y cualquier miembro de esa hermandad cuenta. **Mi lista** guarda la tuya, solo en esta cuenta, y nunca se envía.
- **Cuando un jugador te mata** fuera de campos de batalla y arenas, una ventana pregunta dónde apuntarlo (en tu lista, en la de la hermandad o no) con una nota opcional; si ya estaba en la lista de la hermandad, solo suma la muerte (solo con «Mis muertes en el muro» encendido; ver Privacidad). A mano: `/lm guerra apuntar [hermandad] [nombre][, nota]` (tu objetivo, tu último asesino o un nombre) y `/lm guerra quitar <nombre>`.
- **Cuando hay uno cerca** (placa de nombre, objetivo o ratón): una calavera sobre su placa (espadas cruzadas si es de una hermandad en guerra), un aviso en pantalla, el sonido de aviso de banda y una línea en el chat con la nota, una vez cada 5 minutos por enemigo (cada cosa con su interruptor, Opciones > Avisos > Lista de guerra). La hermandad se entera de dónde lo han visto (con un enlace [Ruta] solo si quien lo vio tiene «Compartir mi posición» encendido): un avistamiento por enemigo cada 5 minutos, como mucho 5 tuyos cada 30 segundos, uno por hermandad en guerra y zona cada 5 minutos para sus miembros que no están apuntados, ninguno desde instancias, nunca de tu lista personal.
- **Recompensas** (Hermandad > Guerra > Recompensas): el maestro y los oficiales ponen precio a la cabeza de un asesino apuntado o de una hermandad en guerra (cualquier miembro cuenta): oro y/o DKP, una vez o por cada cabeza (con un máximo al día por cazador), con fin de 1 día a 4 semanas o sin fecha. A todos los conectados les sale un **cartel de SE BUSCA** (Opciones > Avisos > «Mostrar carteles de se busca» lo quita; la pestaña siempre lo abre). Si matas a uno mientras es tu objetivo y estabas en combate en los 10 segundos anteriores, se te ofrece **Reclamar recompensa** (también desde la pestaña durante 15 minutos); un oficial la acepta o la rechaza (si la acepta el propio cazador, siendo oficial, se muestra como «autoaprobada»). Los DKP aceptados van al libro de botín una sola vez; el oro aceptado queda pendiente hasta que un oficial lo marca pagado (el addon nunca mueve oro). Los oficiales anuncian una recompensa o una cabeza cobrada en el chat de la hermandad o en su canal de Discord con un clic ([formato para el bot](docs/discord-tag.md)). La pestaña lista también las reclamaciones, el oro pendiente y los cazadores (cabezas de la semana y en total).

### Oficiales
- **Pestaña Reclutar** (solo oficiales y maestro): tres plantillas compartidas con comodines (`{hermandad}`, `{conectados}`, `{nivel}`), publicadas en el canal 2 (Comercio) o 1 (General) con un clic, una espera de 10 minutos compartida entre oficiales y un recordatorio opcional que ofrece Publicar con un clic. **Aviso en el chat de la hermandad**: un oficial puede hacer que la información de la hermandad, el mensaje del día, los dos o un texto propio salgan solos en su chat cada 30 a 240 minutos (apagado por defecto, la envía un solo oficial, nunca en combate ni en instancias). **Inactivos** lista a quien lleva 14 o 30 días sin entrar, con rango, última conexión y fecha de ingreso (apuntada desde el día en que LevelMates lo ve por primera vez).

Preparación de banda: **Opciones → Preparación de banda → Abrir editor** (o `/lm raidready config`) permite editar recordatorios privados o publicar requisitos de oficiales/líder de banda para todos, una clase o un rol. `/lm raidready <ID de banda>` combina los mínimos aplicables y extras personales en un informe local de inventario, acceso y bloqueos. [Configuración, límites de API y comprobaciones](docs/raid-readiness.md).

Publicar requisitos de banda comparte con la hermandad los IDs/cantidades exigidos, actividad, destinatarios y autor. Los informes de preparación mantienen en local las cantidades que llevas, extras personales, declaraciones de acceso y bloqueos.

## Privacidad

Todo va solo a tu hermandad, como mensajes de addon. En `/lm opciones` puedes apagar cada parte.

- **Siempre** (mientras "Aparecer en el tablón" esté activado): tu nivel, zona, clase y si estás en grupo.
- **Activado por defecto**, con un interruptor para dejar de hacerlo: tus puntos de hermandad (cuántos niveles, mazmorras, misiones, ayudas, regalos y quedadas); tus otros personajes de la misma hermandad (alts); tus profesiones, su nivel y tus recetas; tu % de XP, solo mientras vas en grupo con un hermano; tus muertes (nivel y zona) en el muro; tu build de talentos (puntos por rama, nivel y el código de la build); tus subidas de nivel, mazmorras con hermanos, botín raro y meta personal en el muro; tu posición en el mapa del mundo (y en los avistamientos de raros), encendida una vez para todos en la 0.7.2 (Opciones > Compartir > «Compartir mi posición» la apaga); tus misiones (emparejar misiones y su progreso), la XP por hora y la XP descansada (encendidas una vez para todos en la 0.7.3).
- **Solo cuando los usas**: las preguntas a tu clase, las macros que compartes, tus deseos, regalos, meta personal, anuncios de mazmorra, quedadas y los grupos a los que te apuntas, el rol que eliges (tanque, sanador, daño) las misiones que publicas en el tablón (título, nivel, zona y tus objetivos), las notas que escribes, lo que ves en el banco de la hermandad al abrirlo y tu equipo con tu raza (cada uno con su interruptor).
- **La lista de guerra**: los asesinos que apuntas en la lista de la hermandad (nombre, clase, hermandad, cuántas veces te han matado, la zona y tu nota) van a la hermandad; mientras «Aparecer en el tablón» esté encendido, también tus avistamientos de un enemigo de las listas de la hermandad (su nombre, la zona y, solo con «Compartir mi posición» encendido, tu posición); tu lista personal nunca sale de tu ordenador. Para saber quién te ha matado, LevelMates lee el resumen de muerte del juego una vez, medio segundo después de morir: nunca en campos de batalla ni arenas, nunca durante el combate, nunca para otra cosa. Es la única excepción escrita a «nada de combate» (Opciones > Avisos > «Preguntar por mi asesino» quita la pregunta). Un asesino que ya está en la lista de la hermandad suma solo una muerte a tu registro únicamente mientras Opciones > Compartir > «Mis muertes en el muro» está encendido; si está apagado no va nada a la hermandad: te sale una línea en el chat («X te ha vuelto a matar») y tu lista personal suma la muerte si está en ella.
- **Recompensas**: una reclamación cuenta a la hermandad el enemigo que mataste, la zona y cuándo. Para ofrecerla, LevelMates solo mira si tu objetivo está muerto y si estabas en combate (el estado básico de las unidades, nunca el registro de combate), mientras tu objetivo es un enemigo con recompensa; la prueba la da el oficial que la acepta. Las recompensas y decisiones de los oficiales (a quién se pagó, qué se debe) las ve toda la hermandad.

Lo que ve toda la hermandad (tus quedadas y aquellas a las que te apuntas, tus entradas del muro, las preguntas a tu clase y tus ofertas del mercadillo) lo guardan tus compañeros y se lo pasan a quien entra después, aunque tú no estés conectado, hasta que caduca (una quedada tras su hora, el muro a la semana, una pregunta al día). Si lo borras, se borra en todos.

LevelMates 0.3 y 0.4 no se ven entre sí: todos necesitáis la 0.4 o posterior.

Si apagas "Aparecer en el tablón", se detiene todo: no envías nada y no ves a nadie. El diario nunca sale de tu ordenador. Los anuncios de grupo del chat público solo se leen, en tu ordenador, y se puede apagar.

## Política

Solo mensajes de addon, a tu propia hermandad. Nada de combate, nunca, con una excepción escrita: después de morir se lee una vez el resumen de muerte del juego para proponerte apuntar a tu asesino en la lista de guerra, y una reclamación de recompensa solo mira si tu objetivo está muerto y si estabas en combate (ver Privacidad). Invitar, susurrar, escribir en el chat y publicar en canales públicos o en el Discord de la hermandad ocurre solo cuando haces clic, nunca por su cuenta. Los mensajes son pequeños, validados y con límite de ritmo, y no se envía nada mientras el juego restringe el chat de addons.

## El libro

- Una sola ventana, el libro de la hermandad: páginas de pergamino, pestañas arriba, los sonidos del propio juego al abrir, cerrar y cambiar de pestaña. Se arrastra a donde quieras; la rueda del ratón pasa las páginas de las listas largas.
- Las cabeceras ordenan donde tiene sentido (Hermanos por nivel o zona; Miembros por nombre, nivel, rango o última conexión), con la flecha del propio juego en la columna ordenada. Los botones que eligen una vista o un filtro abren un desplegable con la opción actual marcada.
- Cada fila lleva su dibujo: la clase de un hermano, el objeto de un deseo o un botín, el tipo de apunte en el muro, el diario y las metas.
- Opciones > El libro: tamaño (deslizador, o el −/+ junto al botón de cerrar), la oscuridad del texto y "Restablecer" la posición si el libro quedó fuera de una pantalla ahora más pequeña. El botón del minimapa sigue también los minimapas cuadrados.
- Capturas: en la página de CurseForge.

## Instalación

Copia la carpeta `LevelMates` en `Interface/AddOns` de tu instalación de WoW Forever y reinicia el juego.

## Comandos

`/lm` (tablón), `/lm lfg`, `/lm diario`, `/lm metas`, `/lm deseos`, `/lm oficios`, `/lm clase`, `/lm alts`, `/lm muro`, `/lm reclutar`, `/lm guerra` (abren una pestaña), `/lm guerra apuntar [hermandad] [nombre][, nota]`, `/lm guerra quitar <nombre>` (la lista de guerra), `/lm ayuda <texto>` (pedir ayuda), `/lm cancelar`, `/lm panico`, `/lm avisos`, `/lm barra` (barra de nivel), `/lm opciones`, `/lm debug`.

Para probarlo solo (hermanos falsos, solo en local, no se envía nada): `/lm sim`, y `/lm sim help`, `lfg`, `pal`, `rested`, `diario`, `metas`, `deseos`, `oficios`, `nivel`, `muro`, `mercadillo`, `quedada`, `raro`, `clase`, `xp`, `muertes`, `puntos`; `/lm sim off` los quita.

Hecho por Diego (Japy01) con ayuda de IA (Claude, de Anthropic).

Licencia: MIT.
