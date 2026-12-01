# Lista de guerra — Fase 2 (recompensas y carteles de SE BUSCA) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La fase 2 de la lista de guerra del addon Forever Guild: recompensas de oficiales (oro y/o DKP, una vez o cada cabeza con máximo al día, caducidad) sobre un asesino de la lista de la hermandad o una hermandad en guerra (`wb`); reclamar una muerte de tu objetivo (`wc`) mirando solo `UnitIsDead("target")` y `UnitAffectingCombat("player")`; aceptar o rechazar (`wa`) con los DKP apuntados una sola vez en el libro de botín y el oro pendiente hasta marcarlo pagado; el cartel de SE BUSCA en el juego; anunciarlo con un clic en el chat de la hermandad y en el canal de Discord enlazado (`[LMB1 …]`); el muro (`bty`/`bhd`); la clasificación de cazadores; y la vista Hermandad → Guerra → Recompensas.

**Architecture:** Tres archivos nuevos tras `WarView.lua` en el `.toc`: `Bounty.lua` (registros `wb`/`wc`/`wa`, reglas de cobro, detección de «murió en mi objetivo», aprobación, DKP con `LT.Post`, oro pendiente/pagado, cazadores), `WantedPoster.lua` (líneas del chat de la hermandad, la línea `[LMB1]` y su envío, la ventana del cartel) y `BountyView.lua` (la vista Recompensas, sus menús, el formulario y las ventanas de reclamar, anunciar y retirar). `WarView.lua` delega en `BountyView` cuando su vista es `bounties` y pone la recompensa en las filas y menús de asesinos y hermandades; `WarWatch.lua` añade la recompensa a avisos y avistamientos sin tocar `ws`; `Loot.lua` admite la operación idempotente en los ajustes; `Feed.lua` aprende `bty`/`bhd`. Ningún registro de la fase 1 (`wk`, `wg`, `ws`) gana campos.

**Tech Stack:** Lua 5.1 (cliente WoW Forever 1.60.1, API de motor Retail); pruebas con node + fengari (`npm test`; una prueba: `node tools/run-lua-test.mjs LevelMates tests/X.test.lua`; varios clientes: `node tests/X.net.mjs` con `tools/lua-net.mjs`); stub del cliente en `tools/wow-stub.lua`.

**Spec:** `docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md` (aprobado): decisiones 6–10, *Datos* (`wb`, `wc`, `wa`, muro `bty`/`bhd`, formato `[LMB1 …]`), *Piezas* (`Bounty.lua`, `WantedPoster.lua`, la vista de `WarView`, la opción de cartel automático), *Qué puede fallar*, *Pruebas* y el punto 5 de *Pruebas en el juego*. La fase 1 está publicada (v0.10.0, plan `docs/superpowers/plans/2026-12-01-levelmates-war-list-phase1.md`).

---

## Antes de empezar

- **Rama:** `feat/recompensas` (cortada de `v1`, la v0.10.0 con la fase 1). Otra persona desarrolla el addon a la vez: no toques otras ramas y **no hagas push**. Commits pequeños, uno por tarea, con mensajes en el estilo del repo (`feat(bounty): …`, `test(bounty): …`, `docs(bounty): …`), sin líneas `Co-Authored-By` ni firmas de IA.
- **Cómo se prueban las cosas aquí:** `tools/run-lua-test.mjs` carga el stub, después **cada archivo listado en `LevelMates/LevelMates.toc` en su orden**, y por último la prueba; un archivo que no esté en el `.toc` no existe para las pruebas. Las pruebas son Lua con `assert`. Ayudas del stub: `STUB.Fire(evento, …)`, `STUB.Advance(segundos)` (avanza el reloj y ejecuta temporizadores y tickers), `STUB.Receive(prefijo, texto, canal, remitente)`, `STUB.sent` (lo enviado; `ns.Comm.Decode(msg)` lo lee), `STUB.printed` (el chat local), `UIErrorsFrame.messages`, `STUB.units[token] = { name, surname, player, guild, classFile, dead }`, `STUB.inCombat` (lo que contesta `UnitAffectingCombat`), `STUB.guildRoles = { Nombre = 2 }` (2 = oficial, 1 = maestro; luego `ns.Roster.InvalidateGuildRoster()`), `STUB.iAmOfficer`, `STUB.Rec{…}` (rellena `id`, `v`, `e` de un registro: `e` un día por delante), `STUB.lastPopup`/`STUB.lastDialog`/`STUB.PressPopup(1|2|3)` (último `StaticPopup_Show` y sus botones), `STUB.lastMenu`/`STUB.MenuEntry(texto)` (último menú), `STUB.lastChat` (última línea de chat; la tarea 1 añade `STUB.chats` y `STUB.blockChat`), `C_Discord` (no existe en el stub: una prueba lo crea con `IsEnabled`). El jugador del stub se llama `Tester` (hermandad `Test Guild`, zona `Mulgore`); sus compañeros: `Mario`, `Ana`, `Luis`.
- **La suite completa** (`npm test`) tarda unos 15–20 minutos (≈280 archivos). Ejecuta la prueba de cada tarea y las vecinas que se indican; la suite completa, al final.
- **fengari es Lua 5.3; el juego, Lua 5.1.** Nada de 5.2+ (ni `goto`, ni `//`, ni operadores de bits) y nada de `unpack` a secas (en fengari no existe: se indexa la tabla); los números que se formatean con `%d` son enteros.
- **Valores secretos de Forever:** toda lectura de la API del juego pasa por `ns.Plain` y va con `pcall`; toda comparación de nombres por `War.SameName`/`ns.Same`.
- **Nada de combate, salvo lo escrito:** `Bounty.lua` solo llama a `UnitIsDead("target")` y `UnitAffectingCombat("player")` (spec, la excepción, punto 2). Ni registro de combate, ni auras, ni hechizos: `tests/policy.test.mjs` sigue en verde.
- **Chat solo con clic:** las líneas al chat de la hermandad y a Discord salen solo de botones o menús (`WP.SayGuild`, `WP.SendDiscord`); la tarea 14 lo hace vigilar por la política. Ningún envío se reintenta solo. El oro **nunca** se mueve.
- **Comprobado:** el código de este plan se ejecutó tarea a tarea sobre una copia limpia de la rama con un script: cada prueba falla con el mensaje indicado antes de implementar y pasa después, las pruebas vecinas pasan, el resultado es idéntico a la implementación de referencia y la suite completa pasa al final (ver la tarea 17).

## Estructura de archivos

| Archivo | Crear / modificar | Responsabilidad |
|---|---|---|
| `tools/wow-stub.lua` | Modificar | `STUB.chats` (cada línea de chat) y `STUB.blockChat` (bloqueo como acción protegida). |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | Modificar | Textos de las recompensas (mismo bloque al final, mismas claves). |
| `LevelMates/Loot.lua` | Modificar | `LT.Post` admite `opts.operation` también con `adj`. |
| `LevelMates/Core.lua`, `Settings.lua` | Modificar | `warPoster` por defecto encendido; su interruptor en Avisos → Lista de guerra; en el modo tranquilo. |
| `LevelMates/Feed.lua` | Modificar | `fe` con `bty` y `bhd`, y sus textos. |
| `LevelMates/Bounty.lua` | Crear | Registros `wb`/`wc`/`wa`, poner/retirar, consultas, «murió en mi objetivo», reclamar, aceptar/rechazar/pagado, oro pendiente, cazadores, aviso al cazador y su entrada del muro. |
| `LevelMates/WarWatch.lua` | Modificar | Avisos y avistamientos dicen la recompensa (sin tocar `ws`). |
| `LevelMates/WantedPoster.lua` | Crear | El cartel en líneas de chat, la línea `[LMB1]` y su envío a Discord, los botones de anunciar, la ventana de SE BUSCA. |
| `LevelMates/BountyView.lua` | Crear | Vista Recompensas (activas, reclamaciones, oro pendiente, cazadores), menús, formulario, ventanas de reclamar, anunciar y retirar. |
| `LevelMates/WarView.lua` | Modificar | Tercera vista (delega en `BountyView`), recompensa en filas y menús de asesinos y hermandades. |
| `LevelMates/LevelMates.toc` | Modificar | `Bounty.lua`, `WantedPoster.lua`, `BountyView.lua` tras `WarView.lua`; notas del addon. |
| `tests/policy.test.mjs`, `tests/run-all.mjs` | Modificar | `ns.SendChat` solo con clic en los archivos de la guerra; la prueba de muestras en la suite. |
| `docs/discord-tag.md`, el spec, `README.md`, `CHANGELOG.md` | Modificar | Formato `LMB1` (con `cl`), recompensas en inglés y español, Privacidad y Política, «Unreleased». |
| `tests/bounty_*.test.lua`, `tests/policy_warchat.test.mjs`, `tests/bounty_sync.net.mjs` | Crear | Pruebas de cada tarea. |

## Huecos del spec y cómo se resuelven aquí

1. **A quién se pone precio.** `t=p` solo a un asesino de la lista de la hermandad (se usa su grafía, y su clase, hermandad y muertes para el cartel y Discord: `wb` no guarda nada de eso); `t=g` solo a una hermandad en guerra. Una recompensa viva por objetivo (`BT.Post` rechaza otra hasta retirarla). Si luego el asesino sale de la lista, la recompensa sigue (se busca por nombre) y el cartel sale con calavera.
2. **Caducidad.** Opciones fijas en el formulario: 1 día, 3 días, 1 semana (por defecto), 2 semanas, 4 semanas, sin fecha. Se guarda como el `e` del registro (explícito); «sin fecha» = la vida del tipo, un año. `BT.NoDate` = más de 300 días entre `v` y `e`. Al caducar, el registro desaparece en todos sin mensaje (el bot lo termina por `ex`).
3. **Una `once` cobrada.** Al aceptar su primera reclamación, el oficial la retira en el mismo clic: se acabó. Las demás reclamaciones pendientes de esa recompensa, como las de una retirada o caducada, solo se pueden rechazar (`BT.Accept` → `gone`).
4. **«Máximo al día por cazador».** Las muertes a menos de 24 horas de la juzgada, antes o después (no día natural, sin husos), contando al reclamar las no rechazadas y al aceptar las aceptadas: aceptar primero la de hoy no hace fallar una de hace tres días.
5. **Varias recompensas para el mismo enemigo.** Si le cubren la suya y la de su hermandad, se reclama la suya (`BT.For` la da primero).
6. **El id de `wc`** (`idRecompensa.NameKey(cazador).n`): `n` es el minuto de la muerte en hexadecimal módulo 16^6 (8 + 1 + 8 + 1 + 6 = 24 caracteres); si ya existiera una reclamación o decisión con ese id se usa el minuto siguiente, así que nunca hereda una decisión antigua.
7. **`wa` guarda más que `s pd lk`:** también `k` (cazador), `n` (enemigo), `go`/`dk` (lo aceptado), `at` (hora de la muerte), `ab` (el oficial que la aceptó: `wa` tiene `writerOwns` y marcar pagado hace dueño al que paga, así que «autoaprobada», el `by=` de Discord y el oro pendiente leen `ab`, que marcar pagado copia sin tocar) y `t`/`g` (el tipo de recompensa y, en una de hermandad, la hermandad: el `ev=claim` de una recompensa ya terminada dice `t=g` y la hermandad). La reclamación vive 30 días y la decisión 365, y la recompensa puede estar ya retirada: el oro pendiente, la clasificación «en total» y el anuncio en Discord no pueden depender de ellas. `accept` exige que `k` sea el cazador del id. Es un tipo nuevo: las 0.10.0 no lo conocen y lo ignoran.
8. **Permisos.** `wb` y `wa` como `wg`/`gan` (solo oficiales: `idOwner`, `accept`, `may`, `relayFrom`, `canAnswer`, `writerOwns`; `wb` además `removerOwns`); `wc` como `wk` (solo el cazador que nombra el id; un miembro solo reenvía las suyas, un oficial las de todos). Lo prueba `bounty_records`, como `war_forge` en la fase 1.
9. **Detección sin eventos de combate.** No hay evento de «mi objetivo murió» fuera del registro de combate: mientras el objetivo es un enemigo con recompensa, un ticker de 0,5 s mira solo `UnitAffectingCombat("player")` y `UnitIsDead("target")`. Un objetivo que ya estaba muerto al elegirlo no cuenta. Las muertes se recuerdan en memoria (15 minutos; una `/reload` las olvida). Se puede reclamar también en campos de batalla y arenas: decide el oficial.
10. **Rechazar una aceptada no se puede** (los DKP ya están; se devuelven en el libro de botín), ni una cuyo apunte DKP (el id fijo de la operación) ya está aquí aunque la decisión no haya llegado. Una aceptada cuya reclamación ya caducó (30 días) sigue en la lista, hecha con los datos de la decisión. Dos oficiales a la vez: gana la última decisión (rev) y el apunte DKP no se repite (tarea 3). Un oficial puede aceptar su propia reclamación (no se impide: hay hermandades con un solo oficial).
11. **El muro.** `bty` lo publica el oficial al ponerla (para una hermandad, `<Hermandad>`); `bhd` lo publica el cazador al recibir la aceptación, para que salga con su nombre, una vez y solo si la muerte es de los dos últimos días (una decisión vista días después se dice en el chat, no en el muro). Los dos respetan «Mi actividad en el muro» como el resto.
12. **Avisos.** Una reclamación nueva en vivo avisa a los oficiales conectados («Hermandad > Guerra > Recompensas > Reclamaciones»); el cazador recibe su decisión una vez (`ns.char.bountySeen`, un año).
13. **El cartel.** Sale en vivo a todos con «Mostrar carteles de se busca» encendido y siempre al oficial que la pone (allí están los botones de anunciar); nunca por la puesta al día al conectarse (podrían ser muchos). Se cierra solo si la recompensa termina. Los botones de anunciar, en el cartel y en los menús, son solo para oficiales.
14. **Chat de la hermandad.** Todas las líneas en el mismo clic; si el juego rechaza la primera no sale nada, si rechaza otra se dice que salió cortado; si lo bloquea como acción protegida (`ADDON_ACTION_BLOCKED`, como en Discord) se dice y se abren las líneas en la ventana de copiar; nunca se reintenta. Los anuncios vuelven a comprobar que quien los manda es oficial.
15. **Discord.** La línea va por `ns.SendChat(línea, "GUILD_DISCORD")` como la de los grupos. Sin Discord (`C_Discord.IsEnabled`), con el envío rechazado o bloqueado (`ADDON_ACTION_BLOCKED`): se dice y se abre «Copiar para Discord» con la línea; nunca se reintenta. Valores cortados a 24 bytes, así la marca cabe siempre entera. Claves sobre el formato del spec: **`cl`** (el id de la reclamación, en `ev=claim`, pedido el 2026-12-01 para que el bot no cuente dos veces una reclamación anunciada dos veces), **`rp`** (para que el bot sepa que una `once` termina con su `claim`) y **`ex`** (el fin, en `ev=new`, para que el bot la termine al caducar sin que nadie mande nada). Se escriben en el spec y en `docs/discord-tag.md`.
16. **Retirar y avisar.** La ventana de retirar tiene tres botones (Retirar / Cancelar / Retirar y avisar en Discord); la línea `ev=end` se hace antes de borrar el registro. Una `once` cobrada termina con su `ev=claim` (`rp=once`), sin `ev=end`.
17. **Cazadores «de la semana»:** desde el lunes a las 00:00 (hora local), por la hora de la muerte; «en total» = lo que guardan las decisiones (un año).
18. **La política.** `policy.test.mjs` solo vigila `SendChatMessage`, y `ns.SendChat` se usa con temporizador en `GuildNotice.lua` (excepción aceptada en noviembre). Para que «solo con clic» quede vigilado en las recompensas, en `War*.lua`, `Bounty*.lua` y `WantedPoster.lua` también `ns.SendChat(` cuenta como acción de clic. `UnitIsDead` y `UnitAffectingCombat` nunca estuvieron prohibidas (las usan `Rares.lua`, `Discord.lua`, `RaidProbe.lua`): la política no cambia para ellas.
19. **La vista Recompensas** es una sola vista con cuatro listas elegidas con el segundo botón (donde está «Mi lista»): Activas, Reclamaciones (un miembro solo ve las suyas), Oro pendiente, Cazadores. Usa las cinco columnas de `B.WARCOLS`: `Board.lua` no cambia.
20. **Un archivo más, `BountyView.lua`:** el spec dice «`WarView.lua` (+2)»; para no llevar `WarView.lua` de 300 a 700 líneas, la vista, sus menús, el formulario y las ventanas van aparte y `WarView.lua` solo delega y añade la recompensa a sus filas y menús.
21. **El bot** (`levelmates-bot`: `src/bounty-tag.js`, la tarjeta en `#se-busca`, `BOUNTY_CHANNEL_ID`) queda fuera de este plan: es otro repositorio y otro plan. Este deja el formato `LMB1` documentado y probado del lado del addon.

### Tarea 1: El entorno de pruebas guarda cada línea de chat y sabe bloquearla

**Files:**
- Modify: `tools/wow-stub.lua` (la línea de `SendChatMessage`, ~línea 378)
- Create: `tests/bounty_stub.test.lua`

Hoy `SendChatMessage` del stub solo guarda la última línea (`STUB.lastChat`); un cartel son 3 o 4 líneas y las pruebas tienen que verlas todas. Además, el juego puede bloquear el envío al canal de Discord enlazado como acción protegida (`ADDON_ACTION_BLOCKED`, que `Discord.lua` ya trata): `STUB.blockChat = true` lo imita (dispara el evento para `LevelMates` y no dice nada). `STUB.lastChat` sigue funcionando igual: ninguna prueba existente cambia.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_stub.test.lua`:

```lua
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
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_stub.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_stub.test.lua: tests/bounty_stub.test.lua:6: attempt to get length of a nil value (field 'chats')
```

- [ ] **Paso 3: Implementa**

En `tools/wow-stub.lua` (línea 378), busca:

```lua
function SendChatMessage(msg, chatType, lang, target) STUB.lastChat = { msg = msg, chatType = chatType or "SAY", lang = lang, target = target } end
```

y sustitúyelo por:

```lua
-- Every line said, in order, in STUB.chats too (the last one stays STUB.lastChat). STUB.blockChat: the game blocks the
-- call as a protected action (ADDON_ACTION_BLOCKED for LevelMates) and nothing is said.
STUB.chats = {}
function SendChatMessage(msg, chatType, lang, target)
	if STUB.blockChat then STUB.Fire("ADDON_ACTION_BLOCKED", "LevelMates", "SendChatMessage()"); return end
	STUB.lastChat = { msg = msg, chatType = chatType or "SAY", lang = lang, target = target }
	STUB.chats[#STUB.chats + 1] = STUB.lastChat
end
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_stub.test.lua
node tools/run-lua-test.mjs LevelMates tests/guild_chat.test.lua
node tools/run-lua-test.mjs LevelMates tests/cheers.test.lua
node tools/run-lua-test.mjs LevelMates tests/discord.test.lua
node tools/run-lua-test.mjs LevelMates tests/help.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_stub.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add tests/bounty_stub.test.lua tools/wow-stub.lua
git commit -m "test(bounty): the stub keeps every chat line and can block chat like a protected action"
```

### Tarea 2: Los textos de las recompensas, en inglés y en español

**Files:**
- Modify: `LevelMates/Locales/enUS.lua` (al final)
- Modify: `LevelMates/Locales/esES.lua` (al final)
- Create: `tests/bounty_locale.test.lua`

Un bloque nuevo **al final** de cada archivo de idioma, mismas claves y mismos `%s`/`%d` en los dos. Ningún texto lleva `|` (van también al chat y a Discord, donde rompería los códigos del juego). La prueba enumera todas las claves que usan las tareas siguientes, también las que se construyen al vuelo (`BTY_BLOCKED_` .. motivo en mayúsculas: `GONE`, `PAID`, `WAITING`, `CAP`).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_locale.test.lua`:

```lua
-- Every bounty string in English and in Spanish, with the same %s/%d (spec 2026-12-01-levelmates-war-list-design, phase 2)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "BTY_VIEW", "BTY_SUB_ACTIVE", "BTY_SUB_CLAIMS", "BTY_SUB_OWED", "BTY_SUB_HUNTERS", "BTY_COL_TARGET", "BTY_COL_REWARD", "BTY_COL_BY",
	"BTY_COL_UNTIL", "BTY_COL_HUNTER", "BTY_COL_KILL", "BTY_COL_STATE", "BTY_COL_WHEN", "BTY_COL_OWED", "BTY_COL_ACCEPTED_BY", "BTY_COL_WEEK",
	"BTY_COL_TOTAL", "BTY_EMPTY", "BTY_EMPTY_OFFICER", "BTY_CLAIMS_EMPTY", "BTY_OWED_EMPTY", "BTY_HUNTERS_EMPTY", "BTY_GOLD", "BTY_DKP", "BTY_ONCE",
	"BTY_EACH", "BTY_UNTIL", "BTY_NO_DATE", "BTY_NO_DATE_SHORT", "BTY_ROW", "BTY_REWARD", "BTY_KILLS", "BTY_SEEN", "BTY_SEEN_AGO", "BTY_POSTED_BY",
	"BTY_ANY_OF", "BTY_POSTER", "BTY_WANTED", "BTY_TO_CHAT", "BTY_TO_DISCORD", "BTY_MENU_POSTER", "BTY_MENU_POST", "BTY_MENU_CLAIM", "BTY_MENU_PAID",
	"BTY_POST_NEW", "BTY_POST", "BTY_ACCEPT", "BTY_REJECT", "BTY_UNCLAIM", "BTY_WITHDRAW", "BTY_WITHDRAW_DISCORD", "BTY_WITHDRAW_ASK", "BTY_WITHDRAWN",
	"BTY_REJECTED", "BTY_PAID", "BTY_STATE_WAITING", "BTY_STATE_OK", "BTY_STATE_OWED", "BTY_STATE_NO", "BTY_OWED_ROW", "BTY_TT_HUNTER", "BTY_FORM_TITLE",
	"BTY_FORM_KIND", "BTY_KIND_PLAYER", "BTY_KIND_GUILD", "BTY_FORM_NAME", "BTY_FORM_GOLD", "BTY_FORM_DKP", "BTY_FORM_REPEAT", "BTY_RP_ONCE", "BTY_RP_EACH",
	"BTY_FORM_CAP", "BTY_FORM_EXPIRY", "BTY_FORM_NOTE", "BTY_EX_1D", "BTY_EX_3D", "BTY_EX_1W", "BTY_EX_2W", "BTY_EX_4W", "BTY_EX_NONE", "BTY_NOT_OFFICER",
	"BTY_NOT_LISTED", "BTY_NOT_AT_WAR", "BTY_BAD_AMOUNT", "BTY_TAKEN", "BTY_GONE", "BTY_ALREADY_OK", "BTY_BLOCKED_GONE", "BTY_BLOCKED_PAID",
	"BTY_BLOCKED_WAITING", "BTY_BLOCKED_CAP", "BTY_CLAIM_ASK", "BTY_CLAIM", "BTY_LATER", "BTY_CLAIMED", "BTY_CLAIM_LATE", "BTY_NEW_CLAIM", "BTY_YOURS_OK",
	"BTY_YOURS_NO", "BTY_DKP_REASON", "BTY_ANNOUNCE_ASK", "BTY_CHAT_HEAD", "BTY_CHAT_HEAD_GUILD", "BTY_CHAT_REWARD", "BTY_CHAT_NOTE", "BTY_CHAT_BY",
	"BTY_CHAT_CLAIM", "BTY_CHAT_SENT", "BTY_CHAT_FAILED", "BTY_CHAT_CUT", "BTY_DC_NEW", "BTY_DC_END", "BTY_DC_SENT", "BTY_DC_FAILED", "BTY_DC_TITLE",
	"BTY_DC_COPY", "FEED_BTY", "FEED_BHD", "OPT_WAR_POSTER", "OPT_WAR_POSTER_TT" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
	assert(not en:find("|", 1, true) and not es:find("|", 1, true), "no | (they go to chat and Discord): " .. k)
end
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_locale.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_locale.test.lua: tests/bounty_locale.test.lua:21: English lacks BTY_VIEW
```

- [ ] **Paso 3: Implementa**

Añade al final de `LevelMates/Locales/enUS.lua`:

```lua
-- War list, phase 2: bounties and wanted posters (spec 2026-12-01-levelmates-war-list-design, decisions 6-10)
L.BTY_VIEW = "Bounties"; L.BTY_SUB_ACTIVE = "Active"; L.BTY_SUB_CLAIMS = "Claims"; L.BTY_SUB_OWED = "Gold owed"; L.BTY_SUB_HUNTERS = "Hunters"
L.BTY_COL_TARGET = "Target"; L.BTY_COL_REWARD = "Reward · terms · note"; L.BTY_COL_BY = "Posted by"; L.BTY_COL_UNTIL = "Until"
L.BTY_COL_HUNTER = "Hunter"; L.BTY_COL_KILL = "Kill · zone"; L.BTY_COL_STATE = "State"; L.BTY_COL_WHEN = "When"
L.BTY_COL_OWED = "Owed"; L.BTY_COL_ACCEPTED_BY = "Accepted by"; L.BTY_COL_WEEK = "Week"; L.BTY_COL_TOTAL = "Total"
L.BTY_EMPTY = "No bounties. The guild master and officers put a price on a killer's or a guild's head."
L.BTY_EMPTY_OFFICER = "No bounties. Post one here, or from a killer's or a guild's row."
L.BTY_CLAIMS_EMPTY = "No claims. Kill an enemy with a bounty while they are your target to claim it."
L.BTY_OWED_EMPTY = "No gold owed to anyone."; L.BTY_HUNTERS_EMPTY = "Nobody has claimed a head yet."
L.BTY_GOLD = "%d gold"; L.BTY_DKP = "%d DKP"; L.BTY_ONCE = "once"; L.BTY_EACH = "each head (%d a day at most)"
L.BTY_UNTIL = "until %s"; L.BTY_NO_DATE = "no end date"; L.BTY_NO_DATE_SHORT = "-"
L.BTY_ROW = "Bounty: %s"; L.BTY_REWARD = "Reward: %s"; L.BTY_KILLS = "Killed the guild %d times"; L.BTY_SEEN = "last seen in %s"
L.BTY_SEEN_AGO = "Last seen in %s, %s ago"; L.BTY_POSTED_BY = "Posted by %s"; L.BTY_ANY_OF = "Any member of <%s>"
L.BTY_POSTER = "Wanted poster"; L.BTY_WANTED = "WANTED"
L.BTY_TO_CHAT = "Announce in guild chat"; L.BTY_TO_DISCORD = "Announce in Discord"
L.BTY_MENU_POSTER = "See the wanted poster"; L.BTY_MENU_POST = "Put a price on their head"; L.BTY_MENU_CLAIM = "Claim bounty (you killed %s)"
L.BTY_MENU_PAID = "Mark paid (%s)"; L.BTY_POST_NEW = "Post bounty"; L.BTY_POST = "Post"
L.BTY_ACCEPT = "Accept"; L.BTY_REJECT = "Reject"; L.BTY_UNCLAIM = "Withdraw my claim"
L.BTY_WITHDRAW = "Withdraw bounty"; L.BTY_WITHDRAW_DISCORD = "Withdraw and tell Discord"; L.BTY_WITHDRAW_ASK = "Withdraw the bounty on %s?"
L.BTY_WITHDRAWN = "Bounty withdrawn."; L.BTY_REJECTED = "%s's claim rejected."; L.BTY_PAID = "Gold to %s marked paid."
L.BTY_STATE_WAITING = "waiting"; L.BTY_STATE_OK = "accepted"; L.BTY_STATE_OWED = "accepted, gold owed"; L.BTY_STATE_NO = "rejected"
L.BTY_OWED_ROW = "%s for %s"; L.BTY_TT_HUNTER = "This week: %d · in all: %d"
L.BTY_FORM_TITLE = "Put a price on a head"; L.BTY_FORM_KIND = "Target"; L.BTY_KIND_PLAYER = "A killer"; L.BTY_KIND_GUILD = "A guild at war"
L.BTY_FORM_NAME = "Name"; L.BTY_FORM_GOLD = "Gold"; L.BTY_FORM_DKP = "DKP"; L.BTY_FORM_REPEAT = "Pays"; L.BTY_RP_ONCE = "Once"; L.BTY_RP_EACH = "Each head"
L.BTY_FORM_CAP = "Max a day"; L.BTY_FORM_EXPIRY = "Ends in"; L.BTY_FORM_NOTE = "Note (optional)"
L.BTY_EX_1D = "1 day"; L.BTY_EX_3D = "3 days"; L.BTY_EX_1W = "1 week"; L.BTY_EX_2W = "2 weeks"; L.BTY_EX_4W = "4 weeks"; L.BTY_EX_NONE = "No end date"
L.BTY_NOT_OFFICER = "Only the guild master and officers post bounties and decide claims."
L.BTY_NOT_LISTED = "%s is not on the guild's killers list: add them first."; L.BTY_NOT_AT_WAR = "The guild is not at war with %s: declare it first."
L.BTY_BAD_AMOUNT = "Write gold (0-%d) and/or DKP (0-%d), more than nothing."; L.BTY_TAKEN = "%s already has a bounty: withdraw it first."
L.BTY_GONE = "That bounty is over (withdrawn or expired)."; L.BTY_ALREADY_OK = "That claim was accepted already."
L.BTY_BLOCKED_GONE = L.BTY_GONE; L.BTY_BLOCKED_PAID = "That bounty was paid already."; L.BTY_BLOCKED_WAITING = "Your claim on that bounty is waiting for an officer."
L.BTY_BLOCKED_CAP = "That hunter has as many heads of this bounty today as it pays."
L.BTY_CLAIM_ASK = "You killed %s. Claim the bounty (%s)?\nAn officer will accept or reject it."; L.BTY_CLAIM = "Claim bounty"; L.BTY_LATER = "Not now"
L.BTY_CLAIMED = "Claim sent for %s: an officer will decide."; L.BTY_CLAIM_LATE = "Too late: a kill is claimed within 15 minutes."
L.BTY_NEW_CLAIM = "%s claims the bounty on %s: Guild > War > Bounties > Claims."
L.BTY_YOURS_OK = "Your claim on %s was accepted: %s."; L.BTY_YOURS_NO = "Your claim on %s was rejected."
L.BTY_DKP_REASON = "Bounty: %s"
L.BTY_ANNOUNCE_ASK = "Head claimed: %s gets %s. Announce it?"
L.BTY_CHAT_HEAD = "WANTED: %s"; L.BTY_CHAT_HEAD_GUILD = "WANTED: any member of <%s>"; L.BTY_CHAT_REWARD = "Reward: %s, %s, %s"
L.BTY_CHAT_NOTE = "\"%s\" (%s)"; L.BTY_CHAT_BY = "Posted by %s"; L.BTY_CHAT_CLAIM = "Head claimed: %s got the bounty on %s (%s)"
L.BTY_CHAT_SENT = "Announced in guild chat."; L.BTY_CHAT_FAILED = "Guild chat refused it: nothing was sent."; L.BTY_CHAT_CUT = "Guild chat refused a line: the poster went out cut."
L.BTY_DC_NEW = "WANTED: %s · %s, %s, %s"; L.BTY_DC_END = "The bounty on %s is withdrawn"
L.BTY_DC_SENT = "Sent to the guild's Discord."; L.BTY_DC_FAILED = "Could not send it to Discord: copy it from the box."
L.BTY_DC_TITLE = "Bounty for Discord"; L.BTY_DC_COPY = "Ctrl+C to copy, then paste it in Discord."
L.FEED_BTY = "put a price on the head of %s"; L.FEED_BHD = "claimed the head of %s"
L.OPT_WAR_POSTER = "Show wanted posters"; L.OPT_WAR_POSTER_TT = "When an officer posts a bounty, show its wanted poster. It can always be opened from Guild > War > Bounties."
```

Añade al final de `LevelMates/Locales/esES.lua`:

```lua
-- Lista de guerra, fase 2: recompensas y carteles de SE BUSCA (spec 2026-12-01-levelmates-war-list-design, decisiones 6-10)
L.BTY_VIEW = "Recompensas"; L.BTY_SUB_ACTIVE = "Activas"; L.BTY_SUB_CLAIMS = "Reclamaciones"; L.BTY_SUB_OWED = "Oro pendiente"; L.BTY_SUB_HUNTERS = "Cazadores"
L.BTY_COL_TARGET = "Objetivo"; L.BTY_COL_REWARD = "Recompensa · condiciones · nota"; L.BTY_COL_BY = "Puesta por"; L.BTY_COL_UNTIL = "Hasta"
L.BTY_COL_HUNTER = "Cazador"; L.BTY_COL_KILL = "Muerte · zona"; L.BTY_COL_STATE = "Estado"; L.BTY_COL_WHEN = "Cuándo"
L.BTY_COL_OWED = "Se debe"; L.BTY_COL_ACCEPTED_BY = "Aceptada por"; L.BTY_COL_WEEK = "Semana"; L.BTY_COL_TOTAL = "Total"
L.BTY_EMPTY = "No hay recompensas. El maestro y los oficiales ponen precio a la cabeza de un asesino o de una hermandad."
L.BTY_EMPTY_OFFICER = "No hay recompensas. Pon una aquí, o desde la fila de un asesino o de una hermandad."
L.BTY_CLAIMS_EMPTY = "No hay reclamaciones. Mata a un enemigo con recompensa mientras es tu objetivo para reclamarla."
L.BTY_OWED_EMPTY = "No se debe oro a nadie."; L.BTY_HUNTERS_EMPTY = "Nadie ha cobrado una cabeza todavía."
L.BTY_GOLD = "%d oro"; L.BTY_DKP = "%d DKP"; L.BTY_ONCE = "una vez"; L.BTY_EACH = "cada cabeza (como mucho %d al día)"
L.BTY_UNTIL = "hasta el %s"; L.BTY_NO_DATE = "sin fecha"; L.BTY_NO_DATE_SHORT = "-"
L.BTY_ROW = "Recompensa: %s"; L.BTY_REWARD = "Recompensa: %s"; L.BTY_KILLS = "Ha matado %d veces a la hermandad"; L.BTY_SEEN = "visto por última vez en %s"
L.BTY_SEEN_AGO = "Visto por última vez en %s, hace %s"; L.BTY_POSTED_BY = "La puso %s"; L.BTY_ANY_OF = "Cualquier miembro de <%s>"
L.BTY_POSTER = "Cartel de se busca"; L.BTY_WANTED = "SE BUSCA"
L.BTY_TO_CHAT = "Anunciar en el chat"; L.BTY_TO_DISCORD = "Anunciar en Discord"
L.BTY_MENU_POSTER = "Ver el cartel de se busca"; L.BTY_MENU_POST = "Poner precio a su cabeza"; L.BTY_MENU_CLAIM = "Reclamar recompensa (mataste a %s)"
L.BTY_MENU_PAID = "Marcar pagado (%s)"; L.BTY_POST_NEW = "Poner recompensa"; L.BTY_POST = "Publicar"
L.BTY_ACCEPT = "Aceptar"; L.BTY_REJECT = "Rechazar"; L.BTY_UNCLAIM = "Retirar mi reclamación"
L.BTY_WITHDRAW = "Retirar recompensa"; L.BTY_WITHDRAW_DISCORD = "Retirar y avisar en Discord"; L.BTY_WITHDRAW_ASK = "¿Retirar la recompensa por %s?"
L.BTY_WITHDRAWN = "Recompensa retirada."; L.BTY_REJECTED = "Reclamación de %s rechazada."; L.BTY_PAID = "Oro a %s marcado como pagado."
L.BTY_STATE_WAITING = "pendiente"; L.BTY_STATE_OK = "aceptada"; L.BTY_STATE_OWED = "aceptada, oro pendiente"; L.BTY_STATE_NO = "rechazada"
L.BTY_OWED_ROW = "%s por %s"; L.BTY_TT_HUNTER = "Esta semana: %d · en total: %d"
L.BTY_FORM_TITLE = "Poner precio a una cabeza"; L.BTY_FORM_KIND = "Objetivo"; L.BTY_KIND_PLAYER = "Un asesino"; L.BTY_KIND_GUILD = "Una hermandad en guerra"
L.BTY_FORM_NAME = "Nombre"; L.BTY_FORM_GOLD = "Oro"; L.BTY_FORM_DKP = "DKP"; L.BTY_FORM_REPEAT = "Paga"; L.BTY_RP_ONCE = "Una vez"; L.BTY_RP_EACH = "Cada cabeza"
L.BTY_FORM_CAP = "Máx. al día"; L.BTY_FORM_EXPIRY = "Termina en"; L.BTY_FORM_NOTE = "Nota (opcional)"
L.BTY_EX_1D = "1 día"; L.BTY_EX_3D = "3 días"; L.BTY_EX_1W = "1 semana"; L.BTY_EX_2W = "2 semanas"; L.BTY_EX_4W = "4 semanas"; L.BTY_EX_NONE = "Sin fecha"
L.BTY_NOT_OFFICER = "Solo el maestro y los oficiales ponen recompensas y deciden las reclamaciones."
L.BTY_NOT_LISTED = "%s no está en la lista de asesinos de la hermandad: apúntalo primero."; L.BTY_NOT_AT_WAR = "La hermandad no está en guerra con %s: declárala primero."
L.BTY_BAD_AMOUNT = "Escribe oro (0-%d) y/o DKP (0-%d), algo más que nada."; L.BTY_TAKEN = "%s ya tiene una recompensa: retírala primero."
L.BTY_GONE = "Esa recompensa ya terminó (retirada o caducada)."; L.BTY_ALREADY_OK = "Esa reclamación ya estaba aceptada."
L.BTY_BLOCKED_GONE = L.BTY_GONE; L.BTY_BLOCKED_PAID = "Esa recompensa ya se cobró."; L.BTY_BLOCKED_WAITING = "Tu reclamación de esa recompensa espera a un oficial."
L.BTY_BLOCKED_CAP = "Ese cazador ya tiene hoy tantas cabezas de esta recompensa como paga."
L.BTY_CLAIM_ASK = "Has matado a %s. ¿Reclamas la recompensa (%s)?\nUn oficial la aceptará o la rechazará."; L.BTY_CLAIM = "Reclamar recompensa"; L.BTY_LATER = "Ahora no"
L.BTY_CLAIMED = "Reclamación enviada por %s: un oficial decidirá."; L.BTY_CLAIM_LATE = "Demasiado tarde: una muerte se reclama en 15 minutos."
L.BTY_NEW_CLAIM = "%s reclama la recompensa por %s: Hermandad > Guerra > Recompensas > Reclamaciones."
L.BTY_YOURS_OK = "Tu reclamación por %s está aceptada: %s."; L.BTY_YOURS_NO = "Tu reclamación por %s está rechazada."
L.BTY_DKP_REASON = "Recompensa: %s"
L.BTY_ANNOUNCE_ASK = "Cabeza cobrada: %s se lleva %s. ¿Lo anuncias?"
L.BTY_CHAT_HEAD = "SE BUSCA: %s"; L.BTY_CHAT_HEAD_GUILD = "SE BUSCA: cualquier miembro de <%s>"; L.BTY_CHAT_REWARD = "Recompensa: %s, %s, %s"
L.BTY_CHAT_NOTE = "«%s» (%s)"; L.BTY_CHAT_BY = "La puso %s"; L.BTY_CHAT_CLAIM = "Cabeza cobrada: %s se lleva la recompensa por %s (%s)"
L.BTY_CHAT_SENT = "Anunciado en el chat de la hermandad."; L.BTY_CHAT_FAILED = "El chat de la hermandad no lo admitió: no se envió nada."; L.BTY_CHAT_CUT = "El chat de la hermandad rechazó una línea: el cartel salió cortado."
L.BTY_DC_NEW = "SE BUSCA: %s · %s, %s, %s"; L.BTY_DC_END = "Retirada la recompensa por %s"
L.BTY_DC_SENT = "Enviado al Discord de la hermandad."; L.BTY_DC_FAILED = "No se pudo enviar a Discord: cópialo de la ventana."
L.BTY_DC_TITLE = "Recompensa para Discord"; L.BTY_DC_COPY = "Ctrl+C para copiar y pégalo en Discord."
L.FEED_BTY = "puso precio a la cabeza de %s"; L.FEED_BHD = "cobró la cabeza de %s"
L.OPT_WAR_POSTER = "Mostrar carteles de se busca"; L.OPT_WAR_POSTER_TT = "Cuando un oficial pone una recompensa, muestra su cartel de se busca. Siempre se puede abrir en Hermandad > Guerra > Recompensas."
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_locale.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_locale.test.lua
node tools/run-lua-test.mjs LevelMates tests/language_force_es.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_locale.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/bounty_locale.test.lua
git commit -m "feat(bounty): bounty texts in English and Spanish"
```

### Tarea 3: `LT.Post` admite una operación también en los ajustes (`adj`)

**Files:**
- Modify: `LevelMates/Loot.lua` (función `LT.Post`, ~línea 213)
- Create: `tests/bounty_ledger.test.lua`

Hoy `LT.Post` (`LevelMates/Loot.lua:204`) solo admite `opts.operation` (el id idempotente de un apunte) con los tipos `att` y `boss`, que es lo que usa el reparto de jefes de `LootRaid.lua`; con `adj` devuelve `false, "bad"`. La decisión 7 pide `LT.Post(cazador, dk, "adj", motivo, { operation = idReclamación })`, así que se admite también `adj`. El id del apunte sigue siendo `"ka" .. S.OwnerRecordId(operation .. ":" .. who)` (18 caracteres): la misma reclamación del mismo cazador da siempre el mismo apunte, lo escriba el oficial que lo escriba, y un segundo `LT.Post` con esa operación devuelve el id existente sin escribir nada.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_ledger.test.lua`:

```lua
-- A bounty's DKP: an adjustment in the loot book with the claim's id as its operation, written once whoever posts it
-- again (spec 2026-12-01-levelmates-war-list-design, decision 7)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local LT = ns.Loot
STUB.iAmOfficer = true
local id = LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a3f" })
assert(id, "an adjustment with an operation")
assert(LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a3f" }) == id, "the same operation: the same entry")
assert(LT.Balance("Mario") == 20 and #LT.Ledger("Mario") == 1, "counted once")
local other = LT.Post("Mario", 20, "adj", "Bounty: Malo Feo", { operation = "1a2b3c4d.0a1b2c3d.1c0a40" })
assert(other and other ~= id and LT.Balance("Mario") == 40, "another claim, another entry")
assert(LT.Post("Mario", 5, "spend", "x", { operation = "o" }) == false, "other kinds still take no operation")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_ledger.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_ledger.test.lua: tests/bounty_ledger.test.lua:9: an adjustment with an operation
```

- [ ] **Paso 3: Implementa**

En `LevelMates/Loot.lua` (línea 213), busca:

```lua
		if kind ~= "att" and kind ~= "boss" then return false, "bad" end
```

y sustitúyelo por:

```lua
		if kind ~= "att" and kind ~= "boss" and kind ~= "adj" then return false, "bad" end   -- adj: a bounty's DKP, once per claim
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_ledger.test.lua
node tools/run-lua-test.mjs LevelMates tests/loot_ledger.test.lua
node tools/run-lua-test.mjs LevelMates tests/loot_dkp.test.lua
node tools/run-lua-test.mjs LevelMates tests/loot_raid.test.lua
node tests/dkp_failover.net.mjs
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_ledger.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Loot.lua tests/bounty_ledger.test.lua
git commit -m "feat(bounty): a DKP adjustment can carry an operation id, written once"
```

### Tarea 4: Opción «Mostrar carteles de se busca»

**Files:**
- Modify: `LevelMates/Core.lua` (`DEFAULTS`, línea 11)
- Modify: `LevelMates/Settings.lua` (Avisos → Lista de guerra, ~línea 194; `S.QUIET_KEYS`, ~línea 198)
- Create: `tests/bounty_settings.test.lua`

El interruptor `warPoster` (encendido por defecto) va bajo la cabecera «Lista de guerra» de Opciones → Avisos, tras «Preguntar por mi asesino». El modo tranquilo lo apaga (entra en `S.QUIET_KEYS`): un cartel que salta solo es justo lo que ese modo calla. `tests/war_settings.test.lua` cuenta solo sus seis interruptores, así que sigue pasando.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_settings.test.lua`:

```lua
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
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_settings.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_settings.test.lua: tests/bounty_settings.test.lua:7: on by default
```

- [ ] **Paso 3: Implementa**

En `LevelMates/Core.lua` (línea 11), busca:

```lua
	warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true,   -- the war list's notices (spec 2026-12-01)
```

y sustitúyelo por:

```lua
	warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true, warPoster = true,   -- the war list's notices and wanted posters (spec 2026-12-01)
```

En `LevelMates/Settings.lua` (línea 194), busca:

```lua
	Bool(notices, "warAsk", L.OPT_WAR_ASK, L.OPT_WAR_ASK_TT)
	Settings.RegisterAddOnCategory(category)
```

y sustitúyelo por:

```lua
	Bool(notices, "warAsk", L.OPT_WAR_ASK, L.OPT_WAR_ASK_TT)
	Bool(notices, "warPoster", L.OPT_WAR_POSTER, L.OPT_WAR_POSTER_TT)
	Settings.RegisterAddOnCategory(category)
```

En `LevelMates/Settings.lua` (línea 199), busca:

```lua
S.QUIET_KEYS = { "matchNotices", "palNotices", "restedNotices", "wishNotices", "wishRollAlerts", "wishLootAlerts", "levelNotices", "rareNotices", "askNotices", "trainerNotices", "screenNotices", "sound", "stripNotices", "dingBanner", "warSightScreen" }
```

y sustitúyelo por:

```lua
S.QUIET_KEYS = { "matchNotices", "palNotices", "restedNotices", "wishNotices", "wishRollAlerts", "wishLootAlerts", "levelNotices", "rareNotices", "askNotices", "trainerNotices", "screenNotices", "sound", "stripNotices", "dingBanner", "warSightScreen", "warPoster" }
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_settings.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_settings.test.lua
node tools/run-lua-test.mjs LevelMates tests/settings_defaults.test.lua
node tools/run-lua-test.mjs LevelMates tests/settings.test.lua
node tools/run-lua-test.mjs LevelMates tests/settings_layout.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_settings.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Core.lua LevelMates/Settings.lua tests/bounty_settings.test.lua
git commit -m "feat(bounty): Show wanted posters switch under Options > Notices"
```

### Tarea 5: El muro conoce `bty` (recompensa puesta) y `bhd` (cabeza cobrada)

**Files:**
- Modify: `LevelMates/Feed.lua` (`F.Text`, ~línea 50; el esquema de `fe`, ~línea 72)
- Create: `tests/bounty_feed.test.lua`

El tipo `fe` amplía su `oneOf` con `bty` (recompensa puesta) y `bhd` (cabeza cobrada), y `F.Text` los escribe («puso precio a la cabeza de X», «cobró la cabeza de X»; el nombre va en `b`, 60 bytes como mucho). Las versiones 0.10.0 descartan esas entradas al validarlas (spec, Datos: «no rompe nada»). Quién publica cada una se ve en las tareas 6 (`bty`, el oficial) y 8 (`bhd`, el cazador).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_feed.test.lua`:

```lua
-- The guild wall knows two more kinds: a bounty posted (bty) and a head claimed (bhd), from guildmates too; older
-- versions drop them (spec 2026-12-01-levelmates-war-list-design, Datos: Muro)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local F, C, L = ns.Feed, ns.Comm, ns.L
for _, k in ipairs({ "bty", "bhd" }) do
	STUB.Receive("LVLM2", C.Encode("fe", STUB.Rec{ k = k, a = 0, b = "Malo Feo", t = F.Now() }), "GUILD", "Mario-Testrealm")
end
local texts = {}
for _, e in ipairs(F.List()) do texts[e.k] = F.Text(e) end
assert(texts.bty == string.format(L.FEED_BTY, "Malo Feo"), "a bounty on the wall: " .. tostring(texts.bty))
assert(texts.bhd == string.format(L.FEED_BHD, "Malo Feo"), "a head on the wall: " .. tostring(texts.bhd))
F.Share("bhd", 0, "Otro Malo")
local mine = false
STUB.Advance(5)
for _, m in ipairs(STUB.sent) do local kind, f = C.Decode(m.msg); if kind == "fe" and f.k == "bhd" and f.b == "Otro Malo" then mine = true end end
assert(mine, "mine goes out")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_feed.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_feed.test.lua: tests/bounty_feed.test.lua:12: a bounty on the wall: nil
```

- [ ] **Paso 3: Implementa**

En `LevelMates/Feed.lua` (línea 49), busca:

```lua
	elseif e.k == "r60" then return string.format(L.FEED_R60, e.a)
	elseif e.k == "ach" then local a = ns.Achievements and ns.Achievements.LIST[e.a]; return string.format(L.FEED_ACH, a and ns.Achievements.Link(a.id) or "?") end
```

y sustitúyelo por:

```lua
	elseif e.k == "r60" then return string.format(L.FEED_R60, e.a)
	elseif e.k == "bty" then return string.format(L.FEED_BTY, e.b or "?")   -- the war list's bounties (phase 2): older versions drop these
	elseif e.k == "bhd" then return string.format(L.FEED_BHD, e.b or "?")
	elseif e.k == "ach" then local a = ns.Achievements and ns.Achievements.LIST[e.a]; return string.format(L.FEED_ACH, a and ns.Achievements.Link(a.id) or "?") end
```

En `LevelMates/Feed.lua` (línea 74), busca:

```lua
	fields = { k = C.V.oneOf("lvl", "dun", "itm", "pgl", "dth", "ach"), a = C.V.int(0, 999999), b = C.V.text(60), t = C.V.int(0, 100000000) },
```

y sustitúyelo por:

```lua
	fields = { k = C.V.oneOf("lvl", "dun", "itm", "pgl", "dth", "ach", "bty", "bhd"), a = C.V.int(0, 999999), b = C.V.text(60), t = C.V.int(0, 100000000) },
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_feed.test.lua
node tools/run-lua-test.mjs LevelMates tests/feed.test.lua
node tools/run-lua-test.mjs LevelMates tests/cemetery.test.lua
node tools/run-lua-test.mjs LevelMates tests/achievements.test.lua
node tests/feed_sync.net.mjs
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_feed.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Feed.lua tests/bounty_feed.test.lua
git commit -m "feat(bounty): bounty and claimed-head entries on the guild wall"
```

### Tarea 6: `Bounty.lua` (1/3): los registros `wb`/`wc`/`wa`, poner y retirar recompensas

**Files:**
- Create: `LevelMates/Bounty.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `WarView.lua`)
- Create: `tests/bounty_records.test.lua`

Lo que se construye (`ns.Bounty`, tabla `BT`), sobre el sistema de registros de `Sync.lua`:

- **`wb` recompensa** (solo oficiales, como `wg`/`gan`: `idOwner`, `accept`, `may`, `relayFrom`, `canAnswer`, `writerOwns`, `removerOwns`): id aleatorio de 8 caracteres hexadecimales; campos del spec `t n go dk rp cap nt`; `accept` además exige que pague algo (`go + dk > 0`). La caducidad es el `e` del propio registro (`_exp` al escribirlo): 1 día a 4 semanas, o «sin fecha» = la vida del tipo, un año. Como mucho 50 (`max`/`relayMax`).
- **`wc` reclamación** (el cazador, como `wk`): id `idRecompensa.NameKey(cazador).<minuto>` (ver *Huecos*, 6); `idOwner` = el cazador que nombra el id; `accept` = además el id nombra su recompensa (`b`); `relayFrom`: un miembro solo pasa las suyas en una puesta al día, un oficial las de todos. 30 días; como mucho 20 vivas por cazador (`BT.Claim` lo dice y no reclama; al recibir se descarta la 21.ª) y 1000 en total; la puesta al día pasa las 300 más nuevas. Una reclamación nueva en vivo avisa a los oficiales conectados.
- **`wa` decisión** (solo oficiales, como `wb`): id = el de la reclamación; campos `s pd lk` del spec y además `k n go dk at` (*Huecos*, 7); `accept` exige que `k` sea el cazador que nombra el id. 365 días, 5000 como mucho; la puesta al día pasa las 500 más nuevas. Su `onChange` llama a `BT.OnDecision`, que llega en la tarea 8 (hasta entonces no existe y no se llama).
- **Poner** (`BT.Post`, clic de oficial): un asesino de la lista de la hermandad (`t = "p"`, con la grafía de la lista) o una hermandad en guerra (`t = "g"`), oro 0–100000 y/o DKP 0–10000 enteros, `once`/`each` con su máximo al día (1–20, 3 por defecto), la caducidad y una nota; una recompensa viva por objetivo. Publica `bty` en el muro. **Retirar** (`BT.Withdraw`): solo oficiales. Lo retirado en esta sesión se recuerda (`BT.Kept`) para poder anunciar su fin.
- **Consultas**: `BT.Get`, `BT.List` (las vivas, la más nueva primero), `BT.For(nombre, hermandad)` (la del jugador, si no la de su hermandad; sin hermandad, la que guarda la lista de guerra), `BT.RewardText`, `BT.TermsText`, `BT.UntilText`, `BT.NoDate`.

`tests/bounty_records.test.lua` hace para `wb`/`wc`/`wa` lo que `tests/war_forge.test.lua` hace para `wk`/`wg`: un miembro no puede poner, pasar como reenviada ni retirar en nombre de otro una recompensa o una decisión, ni reclamar en nombre de otro.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_records.test.lua`:

```lua
-- Bounties (wb): only the guild master and officers post them, on a guild killer or a guild at war, with gold and/or
-- DKP, once or each head (a daily cap), an explicit expiry (none = a year); one per target; the wall says it; members
-- cannot post, relay or remove one, and claims (wc) and decisions (wa) keep to their owners (spec
-- 2026-12-01-levelmates-war-list-design, decision 6 and Datos)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, channel, by) STUB.Receive("LVLM2", C.Encode(kind, f), channel or "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos" })

-- a member cannot post
assert(BT.Post({ t = "p", n = "Malo Feo", go = 500 }) == false and not BT.CanPost(), "a member: no")
STUB.iAmOfficer = true
assert(select(2, BT.Post({ t = "p", n = "Nadie Conocido", go = 500 })) == "listed", "a player off the killers list: no")
assert(select(2, BT.Post({ t = "g", n = "Los Azules", go = 500 })) == "listed", "a guild not at war: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo" })) == "amount", "nothing to pay: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = "mucho" })) == "amount", "not a number: no")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = 100001 })) == "amount", "over the cap: no")
-- a killer, 500 gold and 20 DKP, each head 2 a day, a week
local id = BT.Post({ t = "p", n = "malo feo", go = "500", dk = 20, rp = "each", cap = 2, ex = 7 * 86400, nt = "campea el cruce" })
assert(type(id) == "string" and #id == 8, "posted: an 8-character id")
local b = BT.Get(id)
assert(b.n == "Malo Feo" and b.go == 500 and b.dk == 20 and b.rp == "each" and b.cap == 2 and b.nt == "campea el cruce" and b.by == "Tester", "the list's spelling, the amounts and terms")
assert(b.e == GetServerTime() + 7 * 86400 and not BT.NoDate(b) and BT.UntilText(b) == string.format(L.BTY_UNTIL, date("%d/%m", b.e)), "an explicit expiry")
assert(BT.RewardText(b) == string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20) and BT.TermsText(b) == string.format(L.BTY_EACH, 2), "its texts")
assert(select(2, BT.Post({ t = "p", n = "Malo Feo", go = 1 })) == "taken", "one bounty per target")
assert(BT.For("Malo") and BT.For("Malo").id == id, "found by the first name too")
local wall = ns.Feed.List()[1]
assert(wall and wall.k == "bty" and wall.b == "Malo Feo" and wall.who == "Tester", "the wall says it")
-- a guild at war: no date (a year), once
STUB.Advance(1)
War.Declare("Los Rojos")
local gid = BT.Post({ t = "g", n = "los rojos", dk = 50, ex = 0 })
local g = BT.Get(gid)
assert(g.t == "g" and g.n == "Los Rojos" and g.rp == "once" and g.go == 0 and BT.NoDate(g) and BT.UntilText(g) == L.BTY_NO_DATE, "a guild, once, no date")
assert(BT.For("Otro Rojo", "Los Rojos").id == gid and BT.For("Malo Feo", "Los Rojos").id == id, "a member of the guild; a player's own bounty first")
assert(#BT.List() == 2 and BT.List()[1].id == gid, "newest first")
-- withdrawn
assert(BT.Withdraw(gid) and not BT.Get(gid) and #BT.List() == 1, "an officer withdraws")
STUB.iAmOfficer = false
assert(BT.Withdraw(id) == false and BT.Get(id), "a member cannot")

-- received: an officer's bounty counts; a member's is refused, live or "relayed"; a member's tombstone in an
-- officer's name does not end it
send("wb", STUB.Rec{ id = "aaaa1111", t = "p", n = "Malo Feo", go = 10, rp = "once" }, "GUILD", "Mario")
assert(not BT.Get("aaaa1111"), "a member's bounty: refused")
send("wb", STUB.Rec{ id = "aaaa2222", t = "p", n = "Malo Feo", go = 10, rp = "once", o = "Luis" }, "WHISPER", "Mario")
assert(not BT.Get("aaaa2222"), "a member cannot relay an officer's bounty")
send("wb", STUB.Rec{ id = "aaaa3333", t = "p", n = "Malo Feo", rp = "once" }, "GUILD", "Luis")
assert(not BT.Get("aaaa3333"), "an officer's bounty paying nothing: refused")
send("wb", STUB.Rec{ id = "bbbb1111", t = "g", n = "Los Rojos", dk = 5, rp = "once" }, "GUILD", "Luis")
assert(BT.Get("bbbb1111") and BT.Get("bbbb1111").by == "Luis", "an officer's bounty")
send("x", { t = "wb", id = "bbbb1111", o = "Luis", v = GetServerTime() + 500, e = GetServerTime() + 86400 }, "GUILD", "Mario")
assert(BT.Get("bbbb1111"), "a member cannot withdraw it in the officer's name")
local spec = S.Spec("wb")
assert(spec.canAnswer and not spec.canAnswer("Ana") and S.Spec("wa").canAnswer and S.Spec("wa").relayFrom, "officers answer the catch-up of bounties and decisions")

-- claims: only the hunter the id names; decisions: officers only, and the hunter the id names
local cid = "bbbb1111." .. ns.NameKey("Mario") .. ".1c0a3f"
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Ana")
assert(not S.Get("wc", cid), "Ana cannot claim in Mario's name")
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time(), o = "Mario" }, "WHISPER", "Ana")
assert(not S.Get("wc", cid), "nor relay Mario's claim")
send("wc", STUB.Rec{ id = cid, b = "cccc1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Mario")
assert(not S.Get("wc", cid), "the id names its bounty")
send("wc", STUB.Rec{ id = cid, b = "bbbb1111", n = "Otro Rojo", z = "Durotar", at = time() }, "GUILD", "Mario")
assert(S.Get("wc", cid) and S.Get("wc", cid).o == "Mario", "Mario's own claim")
send("wa", STUB.Rec{ id = cid, s = "ok", k = "Mario", n = "Otro Rojo", at = time() }, "GUILD", "Ana")
assert(not S.Get("wa", cid), "a member cannot decide")
send("wa", STUB.Rec{ id = cid, s = "ok", k = "Ana", n = "Otro Rojo", at = time() }, "GUILD", "Luis")
assert(not S.Get("wa", cid), "a decision names the hunter of its claim")
send("wa", STUB.Rec{ id = cid, s = "no", k = "Mario", n = "Otro Rojo", at = time() }, "GUILD", "Luis")
assert(S.Get("wa", cid) and S.Get("wa", cid).d.s == "no", "an officer decides")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_records.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_records.test.lua: tests/bounty_records.test.lua:14: attempt to index a nil value (local 'BT')
```

- [ ] **Paso 3: Implementa**

Crea `LevelMates/Bounty.lua`:

```lua
-- Bounty.lua: bounties on the war list (spec 2026-12-01-levelmates-war-list-design, phase 2, decisions 6, 7 and 9).
-- Three records: wb a bounty (officers only: on a guild killer or a guild at war; gold and/or DKP; once or each head,
-- with a daily cap per hunter; an explicit expiry), wc a claim (the hunter's own, one per kill) and wa an officer's
-- decision on a claim (accepted or rejected, gold paid, the DKP entry). The addon never moves gold: accepted gold is
-- "owed" until an officer marks it paid by hand; accepted DKP goes to the loot book once (LT.Post with the claim's id
-- as its operation).
local _, ns = ...
local BT = {}
ns.Bounty = BT
local L, C, R, S, War = ns.L, ns.Comm, ns.Roster, ns.Sync, ns.War
BT.GOLD_MAX, BT.DKP_MAX, BT.CAP_MAX, BT.CAP = 100000, 10000, 20, 3
BT.DAY, BT.WEEK, BT.YEAR = 86400, 7 * 86400, 365 * 86400
BT.EXPIRY = { 86400, 3 * 86400, 7 * 86400, 14 * 86400, 28 * 86400, 0 }   -- the form's choices; 0 = no date (a year at most)
BT.EXPIRY_DEFAULT = 7 * 86400
BT.CLAIM_LIFE, BT.DECISION_LIFE = 30 * 86400, 365 * 86400
BT.MAX, BT.MAX_CLAIMS, BT.MAX_DECISIONS = 50, 300, 500

local function me() return ns.Me() end
local officer = War.Officer
function BT.CanPost() return officer(me()) end
local function changed() ns.Fire("LM_BOUNTY_CHANGED") end
local function relayFrom(owner, sender) return owner == sender or officer(sender) end   -- someone else's: only an officer relays it
local function amount(v) v = tonumber(v); return v and math.floor(v) or 0 end

-- A claim's id: the bounty's id, the hunter's key and the kill's minute in hex, "1a2b3c4d.0a1b2c3d.1c0a3f" (24 at
-- most: the minute is taken modulo 16^6, only to tell two kills apart).
local function idBounty(id) return type(id) == "string" and id:match("^(%w+)%.%x+%.%x+$") or nil end
local function idHunter(id) return type(id) == "string" and id:match("^%w+%.(%x+)%.%x+$") or nil end
BT.IdBounty, BT.IdHunter = idBounty, idHunter

S.Define("wb", { class = "board", life = BT.YEAR, max = BT.MAX, relayMax = BT.MAX, writerOwns = true, removerOwns = true,
	fields = { t = C.V.oneOf("p", "g"), n = C.V.text(War.NAME), go = C.V.int(0, BT.GOLD_MAX), dk = C.V.int(0, BT.DKP_MAX),
		rp = C.V.oneOf("once", "each"), cap = C.V.int(1, BT.CAP_MAX), nt = C.V.text(War.NOTE) },
	required = { "t", "n", "rp" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and amount(f.go) + amount(f.dk) > 0 end,
	may = function(_, who) return officer(who) end,
	relayFrom = relayFrom,
	canAnswer = function() return officer(ns.Me()) end,
	onChange = function(rec, old, how)
		changed()
		if not rec.dead and not old and (how == "live" or how == "mine") then ns.Fire("LM_BOUNTY_NEW", rec.id, how) end
	end })
S.Define("wc", { class = "board", life = BT.CLAIM_LIFE, max = BT.MAX_CLAIMS, relayMax = BT.MAX_CLAIMS,
	fields = { b = C.V.word(8), n = C.V.text(War.NAME), z = C.V.text(War.ZONE), at = C.V.int(0, 4000000000) },
	required = { "b", "n", "z", "at" },
	idOwner = function(id, owner) return idHunter(id) == ns.NameKey(owner) end,   -- only the hunter the id names
	accept = function(f, owner) return idBounty(f.id) == f.b and idHunter(f.id) == ns.NameKey(owner) end,
	relayFrom = relayFrom,
	onChange = function(rec, old, how)
		changed()
		if how == "live" and not rec.dead and not old and officer(me()) then ns.NoticeAt("war", L.BTY_NEW_CLAIM, rec.o, rec.d.n) end
	end })
S.Define("wa", { class = "board", life = BT.DECISION_LIFE, max = BT.MAX_DECISIONS, relayMax = BT.MAX_DECISIONS, writerOwns = true,
	fields = { s = C.V.oneOf("ok", "no"), pd = C.V.int(0, 1), lk = C.V.word(24), k = C.V.text(48), n = C.V.text(War.NAME),
		go = C.V.int(0, BT.GOLD_MAX), dk = C.V.int(0, BT.DKP_MAX), at = C.V.int(0, 4000000000) },
	required = { "s", "k", "n", "at" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and idHunter(f.id) == ns.NameKey(f.k) end,   -- k: the hunter the id names
	may = function(_, who) return officer(who) end,
	relayFrom = relayFrom,
	canAnswer = function() return officer(ns.Me()) end,
	onChange = function(rec, _, how) changed(); if BT.OnDecision then BT.OnDecision(rec, how) end end })

------------------------------------------------------------------ bounties
-- A bounty as the views want it: { id, t = "p" | "g", n, go, dk, rp = "once" | "each", cap, nt, by, v, e }.
local function entry(r)
	local d = r.d
	return { id = r.id, t = d.t, n = d.n, go = amount(d.go), dk = amount(d.dk), rp = d.rp, cap = amount(d.cap) > 0 and amount(d.cap) or BT.CAP, nt = d.nt, by = r.o, v = r.v, e = r.e }
end
function BT.Get(id) local r = id and S.Get("wb", id); return r and entry(r) or nil end
-- Bounties that ended in this session (withdrawn, or a "once" paid), for the lines that announce their end.
local ended = {}
function BT.Kept(id) return id and (BT.Get(id) or ended[id]) or nil end
-- The live bounties, newest first.
function BT.List()
	local out = {}
	for _, r in ipairs(S.List("wb")) do out[#out + 1] = entry(r) end
	table.sort(out, function(a, b) if a.v ~= b.v then return a.v > b.v end; return a.id < b.id end)
	return out
end
-- The bounty on a player, else on their guild (the guild the game says, else the one the war list keeps), or nil.
function BT.For(name, guild)
	name, guild = War.CleanName(name), War.Clean(guild, War.NAME)
	if name and not guild then
		local found = War.Find(name)
		guild = found and found.killer and found.killer.g or nil
	end
	local byGuild
	for _, b in ipairs(BT.List()) do
		if b.t == "p" and name and War.SameName(b.n, name) then return b end
		if b.t == "g" and guild and b.n:lower() == guild:lower() then byGuild = byGuild or b end
	end
	return byGuild
end
-- "500 gold + 20 DKP": what a bounty (or an accepted claim) pays, as plain text (chat and Discord too).
function BT.RewardText(x)
	local parts, go, dk = {}, amount(x and x.go), amount(x and x.dk)
	if go > 0 then parts[#parts + 1] = string.format(L.BTY_GOLD, go) end
	if dk > 0 then parts[#parts + 1] = string.format(L.BTY_DKP, dk) end
	return table.concat(parts, " + ")
end
-- "once" or "each head (3 a day at most)".
function BT.TermsText(b) return b.rp == "each" and string.format(L.BTY_EACH, b.cap) or L.BTY_ONCE end
-- "until 08/12", or "no end date" (a bounty with no date lives a year).
function BT.NoDate(b) return b.e - b.v > 300 * 86400 end
function BT.UntilText(b) return BT.NoDate(b) and L.BTY_NO_DATE or string.format(L.BTY_UNTIL, date("%d/%m", b.e)) end

-- A whole amount from a box: nil when it is not one; "" counts 0.
local function whole(v, max)
	if v == nil or strtrim(tostring(v)) == "" then return 0 end
	v = tonumber(strtrim(tostring(v)))
	if not v or v < 0 or v > max or v ~= math.floor(v) then return nil end
	return v
end
local function newId()
	local id
	repeat id = string.format("%08x", math.random(0, 2147483646)) until not S.Store("wb")[id]
	return id
end
-- From an officer's click: a bounty. info = { t = "p" (a guild killer) | "g" (a guild at war), n, go, dk, rp = "once" |
-- "each", cap (each: a day, per hunter), ex = seconds until it ends (0: no date), nt }. Its id, or false and why
-- ("officer", "name", "listed", "amount", "taken").
function BT.Post(info)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false, "officer" end
	info = info or {}
	local t, n = info.t == "g" and "g" or "p", nil
	if t == "p" then
		n = War.CleanName(info.n)
		if not n then ns.Say(L.WAR_BAD_NAME); return false, "name" end
		local found = War.Find(n)
		if not (found and found.killer) then ns.Say(L.BTY_NOT_LISTED, n); return false, "listed" end
		n = found.killer.n   -- the list's spelling
	else
		n = War.Clean(info.n, War.NAME)
		if not n then ns.Say(L.WAR_BAD_NAME); return false, "name" end
		local atWar
		for _, g in ipairs(War.Guilds()) do if g.n:lower() == n:lower() then atWar = g.n end end
		if not atWar then ns.Say(L.BTY_NOT_AT_WAR, n); return false, "listed" end
		n = atWar
	end
	local go, dk = whole(info.go, BT.GOLD_MAX), whole(info.dk, BT.DKP_MAX)
	if not go or not dk or go + dk <= 0 then ns.Say(L.BTY_BAD_AMOUNT, BT.GOLD_MAX, BT.DKP_MAX); return false, "amount" end
	for _, b in ipairs(BT.List()) do
		if b.t == t and b.n:lower() == n:lower() then ns.Say(L.BTY_TAKEN, n); return false, "taken" end
	end
	local rp = info.rp == "each" and "each" or "once"
	local cap = rp == "each" and math.min(BT.CAP_MAX, math.max(1, math.floor(tonumber(info.cap) or BT.CAP))) or nil
	local ex = tonumber(info.ex) or BT.EXPIRY_DEFAULT
	ex = ex <= 0 and BT.YEAR or math.min(28 * 86400, math.max(86400, ex))
	local id = newId()
	if not S.Put("wb", id, { t = t, n = n, go = go > 0 and go or nil, dk = dk > 0 and dk or nil, rp = rp, cap = cap,
		nt = War.Clean(info.nt, War.NOTE), _exp = GetServerTime() + ex }) then return false, "bad" end
	ns.Feed.Share("bty", 0, ns.CutUtf8(t == "g" and ("<" .. n .. ">") or n, 60))
	return id
end
-- From an officer's click: the bounty ends now.
function BT.Withdraw(id)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false end
	local b = BT.Get(id)
	if not b or not S.Remove("wb", id) then return false end
	ended[id] = b
	return true
end
```

En `LevelMates/LevelMates.toc` (línea 109), busca:

```
WarView.lua
Sim.lua
```

y sustitúyelo por:

```
WarView.lua
Bounty.lua
Sim.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_records.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_forge.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_lists.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_core.test.lua
node tools/run-lua-test.mjs LevelMates tests/sync_store.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_records.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Bounty.lua LevelMates/LevelMates.toc tests/bounty_records.test.lua
git commit -m "feat(bounty): officers post and withdraw bounties (wb), claims (wc) and decisions (wa) keep to their owners"
```

### Tarea 7: `Bounty.lua` (2/3): «murió en mi objetivo» y la reclamación

**Files:**
- Modify: `LevelMates/Bounty.lua` (al final)
- Create: `tests/bounty_claim.test.lua`

«Murió en mi objetivo» sin registro de combate ni eventos de combate: al cambiar de objetivo (`PLAYER_TARGET_CHANGED`, el mismo evento que ya usa `WarWatch.lua`), si es un jugador enemigo vivo con recompensa, un `C_Timer.NewTicker(0.5)` mira solo `UnitAffectingCombat("player")` (apunta la última vez que estaba en combate) y `UnitIsDead("target")`; se para al cambiar de objetivo o cuando muere. Si murió y estuve en combate en los 10 s anteriores, la muerte se recuerda (en memoria, 15 minutos, las 10 últimas) y se lanza `LM_BOUNTY_KILL` (la ventana «Reclamar recompensa» es de `BountyView.lua`, tarea 12). `BT.Claim(muerte)` (un clic) escribe una sola `wc` por muerte. `BT.Blocked` dice por qué no se puede: `gone` (terminada), `paid` (`once` ya cobrada), `waiting` (`once` con mi reclamación pendiente), `cap` (`each`: tantas reclamaciones no rechazadas en las 24 h anteriores como permite). `BT.Unclaim` retira la mía mientras nadie la ha decidido. También `BT.Claims()` y `BT.Decision(id)` para las vistas.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_claim.test.lua`:

```lua
-- "Claim bounty": an enemy with a bounty dies while they are my target and I was in combat in the 10 s before (only
-- UnitIsDead("target") and UnitAffectingCombat("player")); remembered for 15 minutes; one claim per kill; once: no
-- second claim while one waits or after it was paid; each head: the daily cap (spec 2026-12-01-levelmates-war-list-design, decision 7)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos" })
War.AddKiller("Otro Feo")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, rp = "once", e = GetServerTime() + 7 * 86400 }, "Luis")
send("wb", STUB.Rec{ id = "b0000002", t = "p", n = "Otro Feo", dk = 10, rp = "each", cap = 2, e = GetServerTime() + 7 * 86400 }, "Luis")
local offered = {}
ns.On("LM_BOUNTY_KILL", function(kill, b) offered[#offered + 1] = kill.n .. "|" .. b.id end)
local function target(name, surname, dead) STUB.units.target = { name = name, surname = surname, player = true, guild = "Los Rojos", dead = dead }; STUB.Fire("PLAYER_TARGET_CHANGED") end

-- a fight: I target Malo, fight, he dies a second later
target("Malo", "Feo")
STUB.inCombat = true; STUB.Advance(1)
STUB.units.target.dead = true; STUB.inCombat = false
STUB.Advance(1)
assert(#offered == 1 and offered[1] == "Malo Feo|b0000001", "offered: " .. table.concat(offered, ","))
local kill = BT.KillFor("b0000001")
assert(kill and kill.n == "Malo Feo" and kill.z == "Mulgore", "remembered for the tab")
-- not in combat in the 10 s before: no offer
target("Otro", "Feo")
STUB.Advance(12)   -- I left combat 13 s ago
STUB.units.target.dead = true; STUB.Advance(1)
assert(#offered == 1, "out of combat for more than 10 s: not mine")
-- dead already when I targeted them: no offer
STUB.inCombat = true
target("Otro", "Feo", true); STUB.Advance(2)
assert(#offered == 1, "a corpse I targeted: not my kill")
-- another target before the death: no offer
target("Otro", "Feo"); STUB.Advance(1)
STUB.units.target = { name = "Bicho", player = false }; STUB.Fire("PLAYER_TARGET_CHANGED")
STUB.units.target = { name = "Otro", surname = "Feo", player = true, dead = true }; STUB.Advance(1)
assert(#offered == 1, "the watch ends with another target")
-- no bounty: nobody watched
target("Nadie", "Sin")
STUB.units.target.dead = true; STUB.Advance(1)
assert(#offered == 1, "no bounty, no offer")
STUB.inCombat = false

-- the claim: one record, in my name, once
local id = BT.Claim(kill)
assert(id == "b0000001." .. ns.NameKey("Tester") .. "." .. string.format("%x", math.floor(kill.at / 60) % 16777216), "the claim's id: " .. tostring(id))
local rec = S.Get("wc", id)
assert(rec and rec.o == "Tester" and rec.d.n == "Malo Feo" and rec.d.z == "Mulgore" and rec.d.at == kill.at and rec.d.b == "b0000001", "the record")
assert(select(2, BT.Claim(kill)) == "done" and not BT.KillFor("b0000001"), "one claim per kill")
-- once: a second kill while my claim waits, or after it was paid, is no claim
assert(BT.Blocked(BT.Get("b0000001"), "Tester", time()) == "waiting", "my claim waits")
send("wa", STUB.Rec{ id = id, s = "ok", k = "Tester", n = "Malo Feo", go = 500, pd = 0, at = kill.at }, "Luis")
assert(BT.Blocked(BT.Get("b0000001"), "Ana", time()) == "paid", "paid: nobody claims it again")
assert(BT.Blocked(nil, "Tester", time()) == "gone", "an ended bounty")
-- my own claim withdrawn while it waits (each head)
local k2 = BT.Killed({ n = "Otro Feo", b = "b0000002" })
local c2 = BT.Claim(k2)
assert(c2 and BT.Unclaim(c2) and not S.Get("wc", c2), "withdrawn while it waits")
-- each head: two a day at most (claims not rejected in the 24 h before the kill)
local a = BT.Claim(BT.Killed({ n = "Otro Feo", b = "b0000002" }))
STUB.Advance(61)
local b2 = BT.Claim(BT.Killed({ n = "Otro Feo", b = "b0000002" }))
assert(a and b2 and a ~= b2, "two heads")
STUB.Advance(61)
assert(BT.Killed({ n = "Otro Feo", b = "b0000002" }) == nil and BT.Blocked(BT.Get("b0000002"), "Tester", time()) == "cap", "a third the same day: no")
send("wa", STUB.Rec{ id = a, s = "no", k = "Tester", n = "Otro Feo", at = time() }, "Luis")
assert(BT.Blocked(BT.Get("b0000002"), "Tester", time()) == nil, "a rejected one does not count")
STUB.Advance(86400)
assert(BT.Blocked(BT.Get("b0000002"), "Tester", time()) == nil, "a new day")
-- 15 minutes to claim
local late = BT.Killed({ n = "Otro Feo", b = "b0000002" })
STUB.Advance(901)
assert(not BT.KillFor("b0000002") and select(2, BT.Claim(late)) == "late", "after 15 minutes, too late")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_claim.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_claim.test.lua: tests/bounty_claim.test.lua:23: offered:
```

- [ ] **Paso 3: Implementa**

Añade al final de `LevelMates/Bounty.lua`:

```lua
------------------------------------------------------------------ claims
-- "Died on my target": an enemy with a bounty dies while they are my target and I was in combat in the 10 s before.
-- Only my target's basic state (UnitIsDead) and mine (UnitAffectingCombat), looked at twice a second while my target
-- is an enemy with a bounty; nothing from the combat log (spec, the written exception, point 2). The officer who
-- approves the claim is the proof.
BT.COMBAT_WINDOW, BT.CLAIM_WINDOW, BT.POLL, BT.KEEP_KILLS = 10, 900, 0.5, 10
BT.kills = {}   -- my kills of enemies with a bounty, this session, newest first: { b = the bounty's id, n, z, at = time(), claimed }
local watching, ticker
local lastCombat = -math.huge
local function inCombat() local ok, yes = pcall(UnitAffectingCombat, "player"); return ok and ns.Plain(yes) == true end
local function targetDead() local ok, yes = pcall(UnitIsDead, "target"); return ok and ns.Plain(yes) == true end
local function stop() if ticker then ticker:Cancel(); ticker = nil end; watching = nil end

-- Claims as the views want them, newest kill first: { id, b, n, z, at, hunter, v, s = nil (waiting) | "ok" | "no",
-- pd, go, dk, by (who decided) }.
function BT.Claims()
	local out = {}
	for _, r in ipairs(S.List("wc")) do
		local c = { id = r.id, b = r.d.b, n = r.d.n, z = r.d.z, at = amount(r.d.at), hunter = r.o, v = r.v }
		local dr = S.Get("wa", r.id)
		if dr then c.s, c.pd, c.go, c.dk, c.by = dr.d.s, amount(dr.d.pd), amount(dr.d.go), amount(dr.d.dk), dr.o end
		out[#out + 1] = c
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at > b.at end; return a.id < b.id end)
	return out
end
-- An officer's decision on a claim: its data and its record, or nil.
function BT.Decision(claimId) local r = claimId and S.Get("wa", claimId); return r and r.d or nil, r end
-- Accepted claims on a bounty: of one hunter (else anyone's), killed at or after a time (else ever), but one.
function BT.Accepted(bountyId, hunter, since, except)
	local n, key = 0, hunter and ns.NameKey(hunter)
	for _, r in ipairs(S.List("wa")) do
		if r.d.s == "ok" and r.id ~= except and idBounty(r.id) == bountyId and (not key or idHunter(r.id) == key) and amount(r.d.at) >= (since or 0) then n = n + 1 end
	end
	return n
end
-- Why a hunter may not claim this bounty for a kill at that time, or nil: "gone" (expired or withdrawn), "paid" (once,
-- and paid), "waiting" (once, and their claim waits), "cap" (each head: as many claims in the 24 h before as it allows).
function BT.Blocked(b, hunter, at)
	if not b then return "gone" end
	local key, mine = ns.NameKey(hunter), 0
	if b.rp == "once" and BT.Accepted(b.id) > 0 then return "paid" end
	for _, r in ipairs(S.List("wc")) do
		if r.d.b == b.id and idHunter(r.id) == key then
			local d = S.Get("wa", r.id)
			if not (d and d.d.s == "no") then
				if b.rp == "once" then return "waiting" end
				if amount(r.d.at) > at - BT.DAY and amount(r.d.at) <= at then mine = mine + 1 end
			end
		end
	end
	if b.rp == "each" and mine >= b.cap then return "cap" end
	return nil
end
function BT.ClaimId(bountyId, hunter, at)
	local minute = math.floor(at / 60) % 16777216
	local id
	repeat
		id = string.format("%s.%s.%x", bountyId, ns.NameKey(hunter), minute)
		minute = (minute + 1) % 16777216
	until not S.Store("wc")[id] and not S.Store("wa")[id]
	return id
end

-- My recent kill of a bounty's target that I may still claim (15 minutes, not claimed yet), or nil.
function BT.KillFor(bountyId)
	local now = time()
	for _, k in ipairs(BT.kills) do if k.b == bountyId and not k.claimed and now - k.at <= BT.CLAIM_WINDOW then return k end end
	return nil
end
-- My target, with a bounty, died: remembered for 15 minutes and offered ("Claim bounty", BountyView asks).
function BT.Killed(w)
	local b = BT.Get(w.b) or BT.For(w.n, w.g)
	local at = time()
	if not b or BT.Blocked(b, me(), at) then return nil end
	local kill = { b = b.id, n = w.n, z = War.Zone(), at = at }
	table.insert(BT.kills, 1, kill)
	while #BT.kills > BT.KEEP_KILLS do table.remove(BT.kills) end
	ns.Fire("LM_BOUNTY_KILL", kill, b)
	return kill
end
function BT.Poll()
	if not watching then stop(); return end
	if inCombat() then lastCombat = GetTime() end
	if not War.SameName(War.UnitName("target"), watching.n) then stop(); return end   -- another target meanwhile
	if targetDead() then
		local w = watching
		stop()
		if GetTime() - lastCombat <= BT.COMBAT_WINDOW then BT.Killed(w) end
	end
end
-- My new target: an enemy player with a bounty, alive? Then watched until they die or I change target.
function BT.Watch()
	stop()
	if not War.UnitIsPlayer("target") then return end
	local name = War.UnitName("target")
	if not name or ns.Same(name, me()) or R.IsGuildmate(name) then return end
	local guild = War.UnitGuild("target")
	if guild and guild == ns.GuildKey() then return end
	local b = BT.For(name, guild)
	if not b or targetDead() then return end   -- dead already when I targeted them: not my kill
	watching = { n = name, g = guild, b = b.id }
	if inCombat() then lastCombat = GetTime() end
	ticker = C_Timer.NewTicker(BT.POLL, BT.Poll)
end
-- From a click (the box after the kill, or the tab's menu): the claim of a kill. Its id, or false and why.
function BT.Claim(kill)
	if type(kill) ~= "table" or kill.claimed then return false, "done" end
	if time() - kill.at > BT.CLAIM_WINDOW then ns.Say(L.BTY_CLAIM_LATE); return false, "late" end
	local b = BT.Get(kill.b)
	local why = BT.Blocked(b, me(), kill.at)
	if why then ns.Say(L["BTY_BLOCKED_" .. why:upper()]); return false, why end
	local id = BT.ClaimId(b.id, me(), kill.at)
	if not S.Put("wc", id, { b = b.id, n = kill.n, z = kill.z, at = kill.at }) then return false, "bad" end
	kill.claimed = true
	ns.Say(L.BTY_CLAIMED, kill.n)
	return id
end
-- My own claim, while no officer has decided it: withdrawn.
function BT.Unclaim(claimId)
	local r = claimId and S.Get("wc", claimId)
	if not r or r.o ~= me() or BT.Decision(claimId) then return false end
	return S.Remove("wc", claimId) and true or false
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
ev:SetScript("OnEvent", function() if ns.db then BT.Watch() end end)
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_claim.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_records.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_watch.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_claim.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Bounty.lua tests/bounty_claim.test.lua
git commit -m "feat(bounty): an enemy with a bounty dying on my target can be claimed, once per kill"
```

### Tarea 8: `Bounty.lua` (3/3): aceptar, rechazar, oro pendiente/pagado y cazadores

**Files:**
- Modify: `LevelMates/Bounty.lua` (al final)
- Create: `tests/bounty_decide.test.lua`

- **Aceptar** (`BT.Accept`, clic de oficial): la recompensa tiene que seguir viva; `once` sin otra aceptada; `each` sin pasar el máximo de ese cazador en las 24 h antes de la muerte. Con DKP: `LT.Post(cazador, dk, "adj", "Recompensa: X", { operation = idReclamación })` (tarea 3) y, solo si sale, la decisión `wa` con `s = "ok"`, lo aceptado (`go`, `dk`), el id del apunte (`lk`), `pd = 0` si hay oro, el cazador (`k`), el enemigo (`n`) y la hora de la muerte (`at`). Una `once` se retira en el mismo clic. Aceptar otra vez no escribe nada.
- **Rechazar** (`BT.Reject`): solo una no aceptada. **Pagado** (`BT.MarkPaid`): el oro de una aceptada, una vez. **Oro pendiente** (`BT.Owed`) y **cazadores** (`BT.Hunters`: aceptadas de la semana, desde el lunes, y en total).
- **El cazador** recibe su decisión una vez (`ns.char.bountySeen`, podado al año) con un aviso; si se aceptó y la muerte es de los dos últimos días, publica `bhd` en el muro con su nombre.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_decide.test.lua`:

```lua
-- Officers decide claims: accepted DKP goes to the loot book once (the claim's id is the entry's operation); accepted
-- gold is owed until marked paid (the addon moves no gold); a "once" bounty ends when paid; the daily cap; rejected;
-- the hunter hears it once and the wall says the head (spec 2026-12-01-levelmates-war-list-design, decisions 7 and 9)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, War, C, S, L, LT = ns.Bounty, ns.War, ns.Comm, ns.Sync, ns.L, ns.Loot
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function claim(bounty, hunter, enemy, at)
	local id = bounty .. "." .. ns.NameKey(hunter) .. "." .. string.format("%x", math.floor(at / 60) % 16777216)
	send("wc", STUB.Rec{ id = id, b = bounty, n = enemy, z = "Durotar", at = at }, hunter)
	return id
end
War.AddKiller("Malo Feo"); War.AddKiller("Otro Feo")
STUB.iAmOfficer = true
local once = BT.Post({ t = "p", n = "Malo Feo", go = 500, dk = 20 })
local each = BT.Post({ t = "p", n = "Otro Feo", dk = 10, rp = "each", cap = 1 })
STUB.iAmOfficer = false
local c1 = claim(once, "Mario", "Malo Feo", time())
assert(BT.Accept(c1) == false, "a member cannot accept")
STUB.iAmOfficer = true

-- accepted: 20 DKP once, 500 gold owed, the "once" bounty ends
assert(BT.Accept(c1) == true, "accepted")
local d = BT.Decision(c1)
assert(d.s == "ok" and d.k == "Mario" and d.n == "Malo Feo" and d.go == 500 and d.dk == 20 and d.pd == 0 and d.lk, "the decision keeps what is owed")
assert(LT.Balance("Mario") == 20 and S.Get("lk", d.lk).d.k == "adj" and S.Get("lk", d.lk).d.r == string.format(L.BTY_DKP_REASON, "Malo Feo"), "20 DKP in the loot book")
assert(not BT.Get(once), "a once bounty ends when paid")
assert(select(2, BT.Accept(c1)) == "done" and LT.Balance("Mario") == 20, "accepted again: nothing twice")
S.Put("wa", c1, { s = "no", k = "Mario", n = "Malo Feo", at = time() })   -- another officer rejected meanwhile (the last word wins)...
STUB.Advance(1)
assert(BT.Accept(c1) == false and LT.Balance("Mario") == 20, "...and accepting again cannot pay twice: the bounty is over, the entry exists")
S.Put("wa", c1, d)
-- gold owed until an officer marks it paid
local owed = BT.Owed()
assert(#owed == 1 and owed[1].k == "Mario" and owed[1].go == 500 and owed[1].by == "Tester", "gold owed to Mario")
assert(BT.MarkPaid(c1) and BT.Decision(c1).pd == 1 and #BT.Owed() == 0, "marked paid")
assert(BT.MarkPaid(c1) == false, "once")
-- each head, one a day: the second the same day is refused, a rejected one is fine
local c2 = claim(each, "Ana", "Otro Feo", time())
STUB.Advance(120)
local c3 = claim(each, "Ana", "Otro Feo", time())
assert(BT.Accept(c2) and BT.Get(each), "each head: the bounty stays")
assert(select(2, BT.Accept(c3)) == "cap" and not BT.Decision(c3), "a second head the same day: over the cap")
assert(BT.Reject(c3) and BT.Decision(c3).s == "no", "rejected")
assert(select(2, BT.Reject(c2)) == "done" and BT.Decision(c2).s == "ok", "an accepted claim is not rejected")
assert(LT.Balance("Ana") == 10 and not BT.Decision(c2).go and #BT.Owed() == 0, "DKP only: nothing owed")
-- a claim of a bounty that is gone can only be rejected
local c4 = claim(once, "Luis", "Malo Feo", time())
assert(select(2, BT.Accept(c4)) == "gone", "the bounty is over")

-- the hunters: accepted heads this week and in all
send("wa", STUB.Rec{ id = each .. "." .. ns.NameKey("Ana") .. ".1", s = "ok", k = "Ana", n = "Otro Feo", dk = 10, at = BT.WeekStart() - 3600 }, "Luis")
local h = BT.Hunters()
assert(#h == 2 and h[1].name == "Ana" and h[1].total == 2 and h[1].week == 1 and h[2].name == "Mario" and h[2].total == 1 and h[2].week == 1, "Ana 1 this week, 2 in all; Mario 1")
local t = date("*t", BT.WeekStart())
assert(t.wday == 2 and t.hour == 0 and t.min == 0, "the week starts on Monday")

-- my own claim decided: said once, and an accepted head goes on the wall
STUB.iAmOfficer = false
local mine = each .. "." .. ns.NameKey("Tester") .. ".2"
S.Put("wc", mine, { b = each, n = "Otro Feo", z = "Mulgore", at = time() })
local function said()
	local n = 0
	for _, l in ipairs(STUB.printed) do if l:find(string.format(L.BTY_YOURS_OK, "Otro Feo", string.format(L.BTY_DKP, 10)), 1, true) then n = n + 1 end end
	return n
end
send("wa", STUB.Rec{ id = mine, s = "ok", k = "Tester", n = "Otro Feo", dk = 10, at = time() }, "Luis")
send("wa", STUB.Rec{ id = mine, s = "ok", k = "Tester", n = "Otro Feo", dk = 10, at = time() }, "Luis")   -- again (another officer, a catch-up)
assert(said() == 1, "said once: " .. said())
local wall = ns.Feed.List()[1]
assert(wall.k == "bhd" and wall.who == "Tester" and wall.b == "Otro Feo", "the wall: my head")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_decide.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_decide.test.lua: tests/bounty_decide.test.lua:21: attempt to call a nil value (field 'Accept')
```

- [ ] **Paso 3: Implementa**

Añade al final de `LevelMates/Bounty.lua`:

```lua
------------------------------------------------------------------ decisions
-- From an officer's click: the claim is accepted. DKP goes to the loot book with the claim's id as the entry's
-- operation (never twice, whoever accepts again); gold is owed to the hunter until an officer marks it paid. A "once"
-- bounty ends with it. True, or false and why ("officer", "gone", "paid", "cap", "dkp"); true and "done" when it was
-- accepted already.
function BT.Accept(claimId)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false, "officer" end
	local c = claimId and S.Get("wc", claimId)
	if not c then return false, "gone" end
	local old = BT.Decision(claimId)
	if old and old.s == "ok" then return true, "done" end
	local b = BT.Get(c.d.b)
	if not b then ns.Say(L.BTY_GONE); return false, "gone" end
	local at = amount(c.d.at)
	if b.rp == "once" and BT.Accepted(b.id, nil, nil, claimId) > 0 then ns.Say(L.BTY_BLOCKED_PAID); return false, "paid" end
	if b.rp == "each" and BT.Accepted(b.id, c.o, at - BT.DAY + 1, claimId) >= b.cap then ns.Say(L.BTY_BLOCKED_CAP); return false, "cap" end
	local lk
	if b.dk > 0 then
		lk = ns.Loot.Post(c.o, b.dk, "adj", ns.CutUtf8(string.format(L.BTY_DKP_REASON, c.d.n), 80), { operation = claimId })
		if not lk then return false, "dkp" end
	end
	S.Put("wa", claimId, { s = "ok", pd = b.go > 0 and 0 or nil, lk = lk, k = c.o, n = c.d.n, go = b.go > 0 and b.go or nil, dk = b.dk > 0 and b.dk or nil, at = at })
	if b.rp == "once" and S.Remove("wb", b.id) then ended[b.id] = b end
	return true
end
-- From an officer's click: the claim is rejected (an accepted one stays: its DKP is refunded in the loot book).
function BT.Reject(claimId)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false, "officer" end
	local c = claimId and S.Get("wc", claimId)
	if not c then return false, "gone" end
	local old = BT.Decision(claimId)
	if old and old.s == "ok" then ns.Say(L.BTY_ALREADY_OK); return false, "done" end
	return S.Put("wa", claimId, { s = "no", k = c.o, n = c.d.n, at = amount(c.d.at) }) and true or false
end
-- From an officer's click: the gold of an accepted claim was handed over (by trade or mail, by hand).
function BT.MarkPaid(claimId)
	if not officer(me()) then ns.Say(L.BTY_NOT_OFFICER); return false end
	local d = BT.Decision(claimId)
	if not d or d.s ~= "ok" or amount(d.go) <= 0 or amount(d.pd) == 1 then return false end
	local nd = {}
	for k, v in pairs(d) do nd[k] = v end
	nd.pd = 1
	return S.Put("wa", claimId, nd) and true or false
end
-- Accepted gold not handed over yet, oldest first: { id, k (the hunter), n, go, at, by (who accepted) }.
function BT.Owed()
	local out = {}
	for _, r in ipairs(S.List("wa")) do
		if r.d.s == "ok" and amount(r.d.go) > 0 and amount(r.d.pd) ~= 1 then
			out[#out + 1] = { id = r.id, k = r.d.k, n = r.d.n, go = amount(r.d.go), at = amount(r.d.at), by = r.o }
		end
	end
	table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end; return a.id < b.id end)
	return out
end
-- Monday 00:00 of this week (local time).
function BT.WeekStart(now)
	now = now or time()
	local t = date("*t", now)
	return now - ((t.wday + 5) % 7) * 86400 - t.hour * 3600 - t.min * 60 - t.sec
end
-- The hunters: accepted heads this week (since Monday) and in all (what the decisions keep: a year), most first.
function BT.Hunters()
	local by, out, week = {}, {}, BT.WeekStart()
	for _, r in ipairs(S.List("wa")) do
		if r.d.s == "ok" then
			local h = by[r.d.k]
			if not h then h = { name = r.d.k, week = 0, total = 0 }; by[r.d.k] = h; out[#out + 1] = h end
			h.total = h.total + 1
			if amount(r.d.at) >= week then h.week = h.week + 1 end
		end
	end
	table.sort(out, function(a, b) if a.total ~= b.total then return a.total > b.total end; if a.week ~= b.week then return a.week > b.week end; return a.name < b.name end)
	return out
end

-- A decision on my claim reaches me: said once, and an accepted head goes on the guild wall ("cobró la cabeza de X")
-- when it is at most two days old (a decision met at a later login is said, not put on the wall).
BT.WALL_WITHIN = 2 * 86400
function BT.OnDecision(rec, how)
	if rec.dead or how == "expired" or how == "mine" or rec.d.k ~= me() then return end
	ns.char.bountySeen = ns.char.bountySeen or {}
	local key = rec.id .. ":" .. rec.d.s
	if ns.char.bountySeen[key] then return end
	ns.char.bountySeen[key] = time()
	if rec.d.s == "ok" then
		ns.NoticeAt("war", L.BTY_YOURS_OK, rec.d.n, BT.RewardText(rec.d))
		if time() - amount(rec.d.at) <= BT.WALL_WITHIN then ns.Feed.Share("bhd", 0, ns.CutUtf8(rec.d.n, 60)) end
	else
		ns.NoticeAt("war", L.BTY_YOURS_NO, rec.d.n)
	end
end
-- What OnDecision remembers goes with the decisions (a year).
function BT.Prune()
	local seen, old = ns.char and ns.char.bountySeen, time() - BT.DECISION_LIFE
	for k, at in pairs(seen or {}) do if at < old then seen[k] = nil end end
end
ns.Every("bountySeen", 3600, BT.Prune)
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_decide.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_records.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_claim.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_ledger.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_decide.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Bounty.lua tests/bounty_decide.test.lua
git commit -m "feat(bounty): officers accept or reject claims, DKP once, gold owed until paid, the hunters"
```

### Tarea 9: Avisos y avistamientos dicen la recompensa

**Files:**
- Modify: `LevelMates/WarWatch.lua` (`WW.Describe`, ~línea 56; el manejador de `ws`, ~línea 181)
- Create: `tests/bounty_watch.test.lua`

`WW.WithBounty(texto, nombre, hermandad)` añade «Recompensa: 500 oro + 20 DKP» al aviso propio (`WW.Describe`, que usan el chat y la pantalla) y a la línea de un avistamiento ajeno. El mensaje `ws` **no cambia** (un campo nuevo haría que la validación estricta de las 0.10.0 lo descartara): quien recibe busca la recompensa en sus propios registros con el nombre y la hermandad que ya trae.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_watch.test.lua`:

```lua
-- A notice or a guildmate's sighting of an enemy with a bounty says the reward; the sighting message (ws) stays as it
-- was, the receiver looks the bounty up itself (spec 2026-12-01-levelmates-war-list-design, decision 4 and phase 2)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C, L = ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function last(text) for i = #STUB.printed, 1, -1 do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
War.AddKiller("Malo Feo")
send("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }, "Luis")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once" }, "Luis")
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", go = 50, rp = "each", cap = 3 }, "Luis")
local reward = string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20))
-- my own notice
STUB.units.target = { name = "Malo", surname = "Feo", player = true }
STUB.Fire("PLAYER_TARGET_CHANGED")
local line = last("Malo Feo")
assert(line and line:find(reward, 1, true), "the notice says the reward: " .. tostring(line))
assert(UIErrorsFrame.messages[#UIErrorsFrame.messages]:find(reward, 1, true), "on screen too")
-- a member of the guild at war, not listed: the guild's bounty
STUB.units.mouseover = { name = "Otro", surname = "Rojo", player = true, guild = "Los Rojos" }
STUB.Fire("UPDATE_MOUSEOVER_UNIT")
line = last("Otro Rojo")
assert(line and line:find(string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 50)), 1, true), "the guild's bounty: " .. tostring(line))
-- a guildmate's sighting (after 5 minutes: mine counted as shown): the same ws as before, the reward added here
STUB.Advance(301)
send("ws", { n = "Malo Feo", z = "Bosque" }, "Mario")
line = last("Bosque")
assert(line and line:find("Mario", 1, true) and line:find(reward, 1, true), "a sighting says the reward: " .. tostring(line))
assert(C.SCHEMA.ws.go == nil and C.SCHEMA.ws.b == nil, "nothing added to ws")
-- no bounty: the lines as they were
War.AddKiller("Sin Precio")
STUB.units.target = { name = "Sin", surname = "Precio", player = true }
STUB.Fire("PLAYER_TARGET_CHANGED")
line = last("Sin Precio")
assert(line and not line:find(string.format(L.BTY_ROW, ""), 1, true), "no bounty, no reward: " .. tostring(line))
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_watch.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_watch.test.lua: tests/bounty_watch.test.lua:19: the notice says the reward: |cff7ec8ffForever Guild|r Malo Feo is here: killed the guild 1 times (Tester)
```

- [ ] **Paso 3: Implementa**

En `LevelMates/WarWatch.lua` (línea 54), busca:

```lua
-- The notice's text and the list's note.
```

y sustitúyelo por:

```lua
-- A notice or a sighting of an enemy with a bounty says the reward (looked up here: nothing about it goes in ws).
function WW.WithBounty(text, name, guild)
	local b = ns.Bounty and ns.Bounty.For(name, guild)
	if not b then return text end
	return text .. " · " .. string.format(L.BTY_ROW, ns.Bounty.RewardText(b))
end
-- The notice's text and the list's note.
```

En `LevelMates/WarWatch.lua` (línea 68), busca:

```lua
	return text, note
```

y sustitúyelo por:

```lua
	return WW.WithBounty(text, match.n, match.g or (match.killer and match.killer.g)), note
```

En `LevelMates/WarWatch.lua` (línea 187), busca:

```lua
	local text = string.format(L.WAR_SIGHTED, key, WW.Who(match), f.z, sender)
```

y sustitúyelo por:

```lua
	local text = WW.WithBounty(string.format(L.WAR_SIGHTED, key, WW.Who(match), f.z, sender), key, f.g)
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_watch.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_watch.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_sightings.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_watch_fixes.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_flood.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_watch.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/WarWatch.lua tests/bounty_watch.test.lua
git commit -m "feat(bounty): notices and sightings of an enemy with a bounty say the reward"
```

### Tarea 10: `WantedPoster.lua` (1/2): el cartel en el chat de la hermandad y la línea `[LMB1]` para Discord

**Files:**
- Create: `LevelMates/WantedPoster.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `Bounty.lua`)
- Create: `tests/bounty_announce.test.lua`

Lo que se construye (`ns.WantedPoster`, tabla `WP`; la ventana es la tarea 11):

- **`WP.Facts(b)`**: lo que la lista de guerra sabe del objetivo (clase, hermandad, muertes a la hermandad, última vez visto); para una hermandad, las muertes de sus miembros apuntados.
- **Chat de la hermandad**: `WP.ChatLines(b)` (3 o 4 líneas: quién, recompensa y condiciones, lo que sabemos, la nota y quién la puso; sin `|`, 250 bytes como mucho), `WP.ClaimLines(d)` (una línea para una cabeza cobrada) y `WP.SayGuild(líneas)`, que las dice en el mismo clic con `ns.SendChat` (si el juego rechaza la primera no sale nada; si rechaza otra, avisa de que salió cortado).
- **Discord**: `WP.Tag`/`WP.DiscordLine` hacen `[LMB1 id=… ev=new|claim|end t=p|g n=… g=… c=… go=… dk=… by=… k=… cl=… rp=… ex=…]` + texto para personas: la marca primero, valores sin espacios (`_`) ni `[ ] = |`, 24 bytes como mucho cada uno, la línea entera ≤ 236 bytes. `k` y `cl` (el id de la reclamación) solo en `ev=claim`, `ex` solo en `ev=new`. `WP.SendDiscord(línea)` la manda al canal enlazado (`GUILD_DISCORD`) como los grupos; si no hay Discord, el juego la rechaza o la bloquea (`ADDON_ACTION_BLOCKED`), lo dice y abre «Copiar para Discord» con la línea. Nunca se reintenta sola.
- **Los botones**: `WP.AnnounceBounty(id, "chat" | "discord")`, `WP.AnnounceClaim(idReclamación, …)` (de una `once` ya retirada usa lo que la sesión recuerda o lo que guarda la decisión) y `WP.WithdrawToDiscord(id)` (hace la línea `ev=end` antes de retirar).

Las dos funciones que envían llevan el comentario `-- policy: click paths only (…)`, como `Discord.lua` y `ns.SendChat`; la tarea 14 hace que la política lo vigile en estos archivos.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_announce.test.lua`:

```lua
-- Announcing a bounty: the poster in 3-4 guild chat lines, and the [LMB1 ...] line for the guild's Discord (tag first,
-- values without spaces or [ ] = |, 236 bytes at most, cl= on a claim); a refused or blocked line is said and opens in
-- "Copy for Discord", never sent again (spec 2026-12-01-levelmates-war-list-design, decision 8; docs/discord-tag.md)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, WP, War, C, S, L = ns.Bounty, ns.WantedPoster, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 4 })
War.Seen("Malo Feo", "Bosque")
STUB.iAmOfficer = true
local id = BT.Post({ t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "each", cap = 3, nt = "campea el cruce" })
local b = BT.Get(id)

-- guild chat: who, reward and terms, what we know, the note
local lines = WP.ChatLines(b)
assert(#lines == 4, "four lines: " .. #lines)
assert(lines[1] == "[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_HEAD, "Malo Feo <Los Rojos>"), lines[1])
assert(lines[2] == string.format(L.BTY_CHAT_REWARD, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)), lines[2])
assert(lines[3] == string.format(L.BTY_KILLS, 4) .. " · " .. string.format(L.BTY_SEEN, "Bosque"), lines[3])
assert(lines[4] == string.format(L.BTY_CHAT_NOTE, "campea el cruce", "Tester"), lines[4])
STUB.chats = {}
assert(WP.AnnounceBounty(id, "chat"), "said")
assert(#STUB.chats == 4 and STUB.chats[1].chatType == "GUILD" and STUB.chats[4].msg == lines[4], "four guild lines")
InChatMessagingLockdown = function() return true end
STUB.chats = {}
assert(WP.AnnounceBounty(id, "chat") == false and #STUB.chats == 0, "a lockdown: nothing, and said")
InChatMessagingLockdown = function() return false end

-- Discord: the tag first, clean values, at most 236 bytes
C_Discord = { IsEnabled = function() return true end }
local line = WP.DiscordLine("new", b)
local tag = line:match("^(%[LMB1 [^%]]*%])")
assert(tag, "the tag first: " .. line)
local kv = {}
for k, v in tag:sub(7, -2):gmatch("(%w+)=(%S+)") do kv[k] = v end
assert(kv.id == id and kv.ev == "new" and kv.t == "p" and kv.n == "Malo_Feo" and kv.g == "Los_Rojos" and kv.c == "ROGUE" and kv.go == "500" and kv.dk == "20"
	and kv.by == "Tester" and kv.rp == "each" and kv.ex == tostring(math.floor(b.e / 60)) and not kv.k and not kv.cl, "the new line's keys: " .. tag)
assert(#line <= 236 and line:find(string.format(L.BTY_DC_NEW, "Malo Feo", BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)), 1, true), "and the text: " .. line)
STUB.chats = {}
assert(WP.AnnounceBounty(id, "discord") and STUB.chats[1].chatType == "GUILD_DISCORD" and STUB.chats[1].msg == line, "sent to the linked channel")
-- long names are cut, never past 236; nothing breaks the tag
local long = { id = "abcd1234", t = "p", n = "Nombreñññ Muy=Largo]De[Verdad|Que No Cabe En Nada", go = 100000, dk = 10000, rp = "each", cap = 20, by = "Oficial Con Un Nombre Larguisimo", e = GetServerTime() + 86400, v = GetServerTime() }
local d = { k = "Cazador Con Nombre Larguisimo Tambien", n = long.n, go = 100000, dk = 10000 }
local cid = "abcd1234." .. ns.NameKey("Cazador") .. ".1c0a3f"
for _, ev in ipairs({ "new", "claim", "end" }) do
	local l = WP.DiscordLine(ev, long, ev == "claim" and d or nil, ev == "claim" and cid or nil, "Luis")
	local t = l:match("^(%[LMB1 [^%]]*%])")
	assert(#l <= 236 and t, ev .. ": at most 236 bytes and the tag whole: " .. #l)
	for v in t:sub(7, -2):gmatch("=(%S+)") do assert(not v:find("[%[%]=|]") and #v <= 24, ev .. ": a clean value: " .. v) end
	if ev == "claim" then assert(t:find(" cl=" .. cid, 1, true) and t:find(" k=", 1, true), "a claim carries its claim id and hunter: " .. t) end
end

-- an accepted claim: one guild line, and ev=claim with cl= and k=
local c = id .. "." .. ns.NameKey("Mario") .. ".1c0a3f"
STUB.Receive("LVLM2", C.Encode("wc", STUB.Rec{ id = c, b = id, n = "Malo Feo", z = "Bosque", at = time() }), "GUILD", "Mario-Testrealm")
assert(BT.Accept(c))
STUB.chats = {}
assert(WP.AnnounceClaim(c, "chat") and STUB.chats[1].msg == "[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_CLAIM, "Mario", "Malo Feo", BT.RewardText(b)), "the claim in guild chat")
assert(WP.AnnounceClaim(c, "discord"))
local ct = STUB.chats[2].msg:match("^(%[LMB1 [^%]]*%])")
assert(ct:find(" ev=claim ", 1, true) and ct:find(" k=Mario ", 1, true) and ct:find(" cl=" .. c, 1, true) and ct:find(" by=Tester ", 1, true), "the claim's tag: " .. ct)

-- refused (not linked) or blocked: said, the copy box, never sent again
C_Discord = nil
STUB.chats = {}
assert(WP.AnnounceBounty(id, "discord") == false and #STUB.chats == 0 and ns.DiscordCopy.frame:IsShown() and ns.DiscordCopy.box:GetText() == line, "no Discord here: copy it")
ns.DiscordCopy.frame:Hide()
C_Discord = { IsEnabled = function() return true end }
STUB.blockChat = true
assert(WP.AnnounceBounty(id, "discord") == false and ns.DiscordCopy.frame:IsShown(), "blocked: copy it")
STUB.blockChat = nil
STUB.Advance(120)
assert(#STUB.chats == 0, "never retried on its own")
-- withdrawn with an end line, made before it goes
STUB.chats = {}
assert(WP.WithdrawToDiscord(id) and not BT.Get(id))
assert(STUB.chats[1].msg:find("^%[LMB1 id=" .. id .. " ev=end ") and STUB.chats[1].msg:find(string.format(L.BTY_DC_END, "Malo Feo"), 1, true), "ev=end: " .. STUB.chats[1].msg)
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_announce.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_announce.test.lua: tests/bounty_announce.test.lua:16: attempt to index a nil value (local 'WP')
```

- [ ] **Paso 3: Implementa**

Crea `LevelMates/WantedPoster.lua`:

```lua
-- WantedPoster.lua: SE BUSCA / WANTED (spec 2026-12-01-levelmates-war-list-design, decision 8). The poster of a bounty
-- in 3-4 lines for guild chat, the [LMB1 ...] line for the guild's linked Discord channel (docs/discord-tag.md, second
-- format), and the parchment poster (class icon, name, guild, deaths to the guild, reward, the officer's note, last
-- seen) shown to everyone online when a bounty is posted. Chat and Discord go out only from an officer's click, and a
-- refused line is never sent again on its own.
local _, ns = ...
local WP = {}
ns.WantedPoster = WP
local L, BT, War = ns.L, ns.Bounty, ns.War
WP.MAX, WP.CHAT_MAX, WP.VALUE = 236, 250, 24   -- a Discord line; a guild chat line; a tag value (bytes)

-- What the war list knows of a bounty's target: { class, guild, kills, seenAt, seenZone } (a guild at war: its guild,
-- and the deaths its listed members caused).
function WP.Facts(b)
	local f = {}
	if b.t == "g" then
		f.guild = b.n
		local kills = 0
		for _, k in ipairs(War.Killers()) do if k.g and k.g:lower() == b.n:lower() then kills = kills + k.k end end
		f.kills = kills > 0 and kills or nil
		return f
	end
	local found = War.Find(b.n)
	local k = found and found.killer
	f.class, f.guild, f.kills = k and k.c, k and k.g, k and k.k
	f.seenAt, f.seenZone = War.LastSeen(b.n)
	return f
end
local function plain(s) return (tostring(s or ""):gsub("[%c|]", " ")) end

------------------------------------------------------------------ guild chat
-- The poster as guild chat lines: who, the reward and its terms, what the guild knows of them, the note and who posted.
function WP.ChatLines(b)
	local f = WP.Facts(b)
	local head = b.t == "g" and string.format(L.BTY_CHAT_HEAD_GUILD, b.n) or string.format(L.BTY_CHAT_HEAD, b.n .. (f.guild and (" <" .. f.guild .. ">") or ""))
	local lines = { "[" .. ns.TITLE .. "] " .. head, string.format(L.BTY_CHAT_REWARD, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b)) }
	local facts = {}
	if f.kills then facts[#facts + 1] = string.format(L.BTY_KILLS, f.kills) end
	if f.seenZone then facts[#facts + 1] = string.format(L.BTY_SEEN, f.seenZone) end
	if #facts > 0 then lines[#lines + 1] = table.concat(facts, " · ") end
	lines[#lines + 1] = b.nt and string.format(L.BTY_CHAT_NOTE, b.nt, b.by) or string.format(L.BTY_CHAT_BY, b.by)
	for i, line in ipairs(lines) do lines[i] = ns.CutUtf8(plain(line), WP.CHAT_MAX) end
	return lines
end
-- An accepted claim (its decision's data) as a guild chat line.
function WP.ClaimLines(d)
	return { ns.CutUtf8(plain("[" .. ns.TITLE .. "] " .. string.format(L.BTY_CHAT_CLAIM, d.k, d.n, BT.RewardText(d))), WP.CHAT_MAX) }
end
-- policy: click paths only (the poster's buttons, the tab's menus and the accept box). Line by line; the first one
-- refused stops the rest, and says so.
function WP.SayGuild(lines)
	for i, line in ipairs(lines) do
		if not ns.SendChat(line, "GUILD") then ns.Say(i == 1 and L.BTY_CHAT_FAILED or L.BTY_CHAT_CUT); return false end
	end
	ns.Say(L.BTY_CHAT_SENT)
	return true
end

------------------------------------------------------------------ Discord
-- A tag value: no spaces ("_"), no "[", "]", "=" or "|", at most max bytes (24 by default).
local function val(v, max) return ns.CutUtf8((tostring(v or ""):gsub("%s", "_"):gsub("[%]%[=|]", "")), max or WP.VALUE) end
-- "[LMB1 id=... ev=new|claim|end ...]". b: the bounty (or what was kept of it); for a claim, d = its decision's data,
-- claimId its id (cl=, so the bot can ignore one announced twice) and by = the officer who accepted.
function WP.Tag(ev, b, d, claimId, by)
	local f = WP.Facts(b)
	local parts = { "LMB1", "id=" .. val(b.id, 8), "ev=" .. ev, "t=" .. b.t, "n=" .. val(b.n) }
	if b.t == "p" and f.guild then parts[#parts + 1] = "g=" .. val(f.guild) end
	if f.class then parts[#parts + 1] = "c=" .. val(f.class, 16) end
	local go, dk = math.floor(tonumber((d or b).go) or 0), math.floor(tonumber((d or b).dk) or 0)
	if go > 0 then parts[#parts + 1] = "go=" .. go end
	if dk > 0 then parts[#parts + 1] = "dk=" .. dk end
	parts[#parts + 1] = "by=" .. val(by or (ev == "new" and b.by) or ns.Me())
	if ev == "claim" and d then parts[#parts + 1] = "k=" .. val(d.k); parts[#parts + 1] = "cl=" .. val(claimId) end
	if b.rp then parts[#parts + 1] = "rp=" .. b.rp end
	if ev == "new" and b.e then parts[#parts + 1] = "ex=" .. math.floor(b.e / 60) end
	return "[" .. table.concat(parts, " ") .. "]"
end
-- The whole line: the tag first, then text for people (what gets cut); at most 236 bytes.
function WP.DiscordLine(ev, b, d, claimId, by)
	local tag = WP.Tag(ev, b, d, claimId, by)
	local text
	if ev == "new" then text = string.format(L.BTY_DC_NEW, b.n, BT.RewardText(b), BT.TermsText(b), BT.UntilText(b))
	elseif ev == "claim" then text = string.format(L.BTY_CHAT_CLAIM, d.k, d.n, BT.RewardText(d))
	else text = string.format(L.BTY_DC_END, b.n) end
	text = plain("[" .. ns.TITLE .. "] " .. text)
	local line = tag .. " " .. ns.CutUtf8(text, math.max(0, WP.MAX - #tag - 1))
	if #line > WP.MAX then line = ns.CutUtf8(line, WP.MAX) end
	return line
end
local sending, refused = false, false
-- policy: click paths only (the poster's buttons, the tab's menus, the accept and withdraw boxes). Not linked, refused
-- or blocked: said, and the line opens in "Copy for Discord"; never sent again on its own.
function WP.SendDiscord(line)
	local ok = ns.Discord.Available()
	if ok then
		sending, refused = true, false
		ok = ns.SendChat(line, "GUILD_DISCORD") and not refused
		sending = false
	end
	if not ok then
		ns.Say(L.BTY_DC_FAILED)
		ns.DiscordCopy.OpenText(line, L.BTY_DC_TITLE, L.BTY_DC_COPY)
		return false
	end
	ns.Say(L.BTY_DC_SENT)
	return true
end
local blocked = CreateFrame("Frame")
blocked:RegisterEvent("ADDON_ACTION_BLOCKED")
blocked:SetScript("OnEvent", function(_, _, addon) if addon == "LevelMates" and sending then refused = true end end)

-- The buttons' work. where = "chat" | "discord".
function WP.AnnounceBounty(id, where)
	local b = BT.Get(id)
	if not b then ns.Say(L.BTY_GONE); return false end
	if where == "discord" then return WP.SendDiscord(WP.DiscordLine("new", b)) end
	return WP.SayGuild(WP.ChatLines(b))
end
function WP.AnnounceClaim(claimId, where)
	local d, r = BT.Decision(claimId)
	if not d or d.s ~= "ok" then return false end
	if where ~= "discord" then return WP.SayGuild(WP.ClaimLines(d)) end
	-- a "once" bounty ended with its claim: what this session kept of it, else what the decision says
	local b = BT.Kept(BT.IdBounty(claimId)) or { id = BT.IdBounty(claimId), t = "p", n = d.n }
	return WP.SendDiscord(WP.DiscordLine("claim", b, d, claimId, r.o))
end
-- An officer's withdrawal, said in Discord (ev=end) from the withdraw box's button: the line is made before it goes.
function WP.WithdrawToDiscord(id)
	local b = BT.Get(id)
	if not b then return false end
	local line = WP.DiscordLine("end", b)
	if not BT.Withdraw(id) then return false end
	return WP.SendDiscord(line)
end
```

En `LevelMates/LevelMates.toc` (línea 110), busca:

```
Bounty.lua
Sim.lua
```

y sustitúyelo por:

```
Bounty.lua
WantedPoster.lua
Sim.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_announce.test.lua
node tools/run-lua-test.mjs LevelMates tests/discord_copy.test.lua
node tools/run-lua-test.mjs LevelMates tests/discord_tag.test.lua
node tools/run-lua-test.mjs LevelMates tests/blocked_report.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_announce.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/LevelMates.toc LevelMates/WantedPoster.lua tests/bounty_announce.test.lua
git commit -m "feat(bounty): announce a bounty or a claimed head in guild chat or Discord, from a click"
```

### Tarea 11: `WantedPoster.lua` (2/2): la ventana de SE BUSCA

**Files:**
- Modify: `LevelMates/WantedPoster.lua` (al final)
- Create: `tests/bounty_poster.test.lua`

La ventana (`SK.Window`, movible con `SK.Remember`, se cierra con Esc): pergamino sea cual sea el tema del libro (el color y el dibujo de página del tema `parchment`), tinta oscura y título rojo; los textos llevan `lmKeep` para que el repaso de tinta del libro no los toque. Icono de clase (`ns.Board.SetClassIcon`), calavera si no se sabe la clase, espadas cruzadas para una hermandad. Botones «Anunciar en el chat» y «Anunciar en Discord» solo para oficiales. `LM_BOUNTY_NEW` (en vivo o mía, nunca de la puesta al día) la abre si `warPoster` está encendido, y siempre al oficial que la pone; `LM_BOUNTY_CHANGED` la mantiene al día y la cierra si la recompensa termina.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_poster.test.lua`:

```lua
-- The wanted poster: a parchment window with the class icon, name, guild, deaths to the guild, reward, the officer's
-- note and last seen; it shows by itself to everyone online when a bounty is posted (not with "Show wanted posters"
-- off, not for bounties met at login), always for the officer who posts; officers get the announce buttons; it
-- follows its bounty (spec 2026-12-01-levelmates-war-list-design, decision 8)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local BT, WP, War, C, L = ns.Bounty, ns.WantedPoster, ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by, channel) STUB.Receive("LVLM2", C.Encode(kind, f), channel or "GUILD", by .. "-Testrealm") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 4 })
War.Seen("Malo Feo", "Bosque")
STUB.Advance(120)

-- an officer posts: everyone online gets the poster
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once", nt = "campea el cruce" }, "Luis")
local f = WP.frame
assert(f and f:IsShown() and WP.id == "b0000001", "the poster shows by itself")
assert(f.title.text == L.BTY_WANTED and f.name.text == "Malo Feo" and f.guild.text == "<Los Rojos>" and f.kills.text == string.format(L.BTY_KILLS, 4), "who: " .. tostring(f.name.text))
assert(f.icon.texture == "Interface/TargetingFrame/UI-Classes-Circles" and f.icon:IsShown(), "the class icon")
assert(f.reward.text == string.format(L.BTY_REWARD, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20)), "the reward: " .. f.reward.text)
assert(f.note.text == "\"campea el cruce\"" and f.seen.text == string.format(L.BTY_SEEN_AGO, "Bosque", string.format(L.J_DUR_M, 2)) and f.by.text == string.format(L.BTY_POSTED_BY, "Luis"), "note, last seen, who posted: " .. f.seen.text)
assert(f.page.colorTexture[1] == ns.Skin.THEMES.parchment.page[1] and f.title.lmKeep and f.title.color[1] == WP.RED[1], "parchment and ink whatever the theme")
assert(not f.chat:IsShown() and not f.discord:IsShown(), "a member: no announce buttons")
-- a guild at war: crossed swords, "any member of"
f:Hide()
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", dk = 5, rp = "once" }, "Luis")
assert(f:IsShown() and f.name.text == string.format(L.BTY_ANY_OF, "Los Rojos") and f.icon.texture == WP.SWORDS and f.guild.text == "" and f.kills.text == string.format(L.BTY_KILLS, 4), "a guild's poster")
-- switched off: no poster by itself; still opened from the tab
f:Hide()
ns.db.settings.warPoster = false
send("wb", STUB.Rec{ id = "b0000003", t = "p", n = "Otro Malo", go = 5, rp = "once" }, "Luis")
assert(not f:IsShown(), "off: nothing pops up")
assert(WP.Show("b0000003") and f:IsShown() and f.name.text == "Otro Malo" and f.icon.texture == WP.SKULL, "opened by hand; a skull without a class")
ns.db.settings.warPoster = true
f:Hide()
-- a catch-up at login is no news
send("wb", STUB.Rec{ id = "b0000004", t = "p", n = "Viejo Malo", go = 5, rp = "once", o = "Luis" }, "Luis", "WHISPER")
assert(BT.Get("b0000004") and not f:IsShown(), "a bounty met at login is not shown by itself")
-- the officer who posts sees it with the buttons, even switched off
ns.db.settings.warPoster = false
STUB.iAmOfficer = true
War.AddKiller("Nuevo Malo")
local id = BT.Post({ t = "p", n = "Nuevo Malo", go = 100 })
assert(f:IsShown() and WP.id == id and f.chat:IsShown() and f.discord:IsShown(), "mine: the poster with the announce buttons")
STUB.chats = {}
f.chat.scripts.OnClick(f.chat)
assert(#STUB.chats >= 3 and STUB.chats[1].chatType == "GUILD", "the chat button says it")
-- it follows its bounty: withdrawn, it closes
BT.Withdraw(id)
assert(not f:IsShown(), "withdrawn: closed")
assert(WP.Show(id) == false, "an ended bounty has no poster")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_poster.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_poster.test.lua: tests/bounty_poster.test.lua:18: the poster shows by itself
```

- [ ] **Paso 3: Implementa**

Añade al final de `LevelMates/WantedPoster.lua`:

```lua
------------------------------------------------------------------ the poster
-- A parchment window whatever the book's theme: dark ink, a red title, the target's class icon (crossed swords for a
-- guild at war, a skull when the class is unknown). Officers get the two announce buttons.
WP.W, WP.H = 300, 420
WP.INK, WP.RED = { 0.22, 0.13, 0.05 }, { 0.50, 0.08, 0.04 }
WP.SKULL, WP.SWORDS = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8", "Interface\\Icons\\Ability_DualWield"
local function text(f, font, y, size, color)
	local fs = f:CreateFontString(nil, "OVERLAY", font)
	fs:SetPoint("TOP", 0, y); fs:SetWidth(size); fs:SetJustifyH("CENTER"); fs:SetWordWrap(true)
	fs:SetTextColor((color or WP.INK)[1], (color or WP.INK)[2], (color or WP.INK)[3])
	fs.lmKeep = true   -- the book's ink pass leaves the poster's ink alone
	return fs
end
local function build()
	local SK = ns.Skin
	local f = SK.Window("LevelMatesWantedPoster", UIParent)
	WP.frame = f
	f:SetSize(WP.W, WP.H); f:SetFrameStrata("DIALOG")
	SK.Remember(f, "wantedPoster", "CENTER", -260, 40)
	tinsert(UISpecialFrames, "LevelMatesWantedPoster")
	if f.page then
		local paper = SK.THEMES.parchment.page
		f.page:SetColorTexture(paper[1], paper[2], paper[3], paper[4])
		if SK.HasAtlas(SK.PAGE) then f.page:SetAtlas(SK.PAGE) end
	end
	f.title = text(f, "GameFontNormalHuge", -30, WP.W - 24, WP.RED)
	f.icon = f:CreateTexture(nil, "ARTWORK")
	f.icon:SetSize(64, 64); f.icon:SetPoint("TOP", 0, -62)
	f.name = text(f, "GameFontNormalLarge", -134, WP.W - 24)
	f.guild = text(f, "GameFontHighlight", -158, WP.W - 24)
	f.kills = text(f, "GameFontHighlight", -180, WP.W - 24)
	f.reward = text(f, "GameFontNormalLarge", -210, WP.W - 24, WP.RED)
	f.terms = text(f, "GameFontHighlightSmall", -236, WP.W - 24)
	f.note = text(f, "GameFontHighlight", -262, WP.W - 40)
	f.seen = text(f, "GameFontHighlightSmall", -318, WP.W - 24)
	f.by = text(f, "GameFontHighlightSmall", -338, WP.W - 24)
	local function button(label, x, fn)
		local b = SK.Button(f)
		b:SetSize(130, 22); b:SetPoint("BOTTOM", x, 14); b:SetText(label)
		b:SetScript("OnClick", fn)
		return b
	end
	f.chat = button(L.BTY_TO_CHAT, -68, function() WP.AnnounceBounty(WP.id, "chat") end)
	f.discord = button(L.BTY_TO_DISCORD, 68, function() WP.AnnounceBounty(WP.id, "discord") end)
	f:Hide()
end
-- The poster's texts for a bounty, in order (also what the tests read).
function WP.Fill(b)
	local f, facts = WP.frame, WP.Facts(b)
	if f.TitleText then f.TitleText:SetText(L.BTY_POSTER) end
	f.title:SetText(L.BTY_WANTED)
	if b.t == "g" then
		f.icon:SetTexture(WP.SWORDS); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		f.icon:SetTexture(WP.SKULL); f.icon:SetTexCoord(0, 1, 0, 1)
		if facts.class then ns.Board.SetClassIcon(f.icon, facts.class) end
	end
	f.icon:Show()
	f.name:SetText(b.t == "g" and string.format(L.BTY_ANY_OF, b.n) or b.n)
	f.guild:SetText(b.t == "p" and facts.guild and ("<" .. facts.guild .. ">") or "")
	f.kills:SetText(facts.kills and string.format(L.BTY_KILLS, facts.kills) or "")
	f.reward:SetText(string.format(L.BTY_REWARD, BT.RewardText(b)))
	f.terms:SetText(BT.TermsText(b) .. " · " .. BT.UntilText(b))
	f.note:SetText(b.nt and ("\"" .. b.nt .. "\"") or "")
	f.seen:SetText(facts.seenAt and string.format(L.BTY_SEEN_AGO, facts.seenZone or "?", ns.Journal.Short(math.max(0, time() - facts.seenAt))) or "")
	f.by:SetText(string.format(L.BTY_POSTED_BY, b.by))
	local boss = BT.CanPost()
	f.chat:SetShown(boss); f.discord:SetShown(boss)
end
-- Opened from the tab, or by itself when a bounty is posted. False when the bounty is gone.
function WP.Show(id)
	local b = BT.Get(id)
	if not b then return false end
	if not WP.frame then build() end
	WP.id = id
	WP.Fill(b)
	WP.frame:Show()
	return true
end
-- A new bounty: the poster for everyone online ("Show wanted posters" in Options > Notices), and always for the officer
-- who posted it (its announce buttons are there). A bounty met at login is not shown by itself.
ns.On("LM_BOUNTY_NEW", function(id, how) if how == "mine" or ns.db.settings.warPoster then WP.Show(id) end end)
-- The poster shown follows its bounty (withdrawn: it closes).
ns.On("LM_BOUNTY_CHANGED", function()
	if not (WP.frame and WP.frame:IsShown()) then return end
	local b = BT.Get(WP.id)
	if b then WP.Fill(b) else WP.frame:Hide() end
end)
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_poster.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_announce.test.lua
node tools/run-lua-test.mjs LevelMates tests/skin.test.lua
node tools/run-lua-test.mjs LevelMates tests/theme_dark.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_poster.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/WantedPoster.lua tests/bounty_poster.test.lua
git commit -m "feat(bounty): the wanted poster, shown to everyone online when a bounty is posted"
```

### Tarea 12: Hermandad → Guerra → Recompensas: la vista, sus filas y menús (`BountyView.lua` 1/2)

**Files:**
- Create: `LevelMates/BountyView.lua`
- Modify: `LevelMates/WarView.lua` (cabecera, `WV.Visible`, `WV.Headers`, `WV.EmptyText`, `WV.Fill`, `WV.Build`, `WV.RefreshButtons`, `WV.Tooltip`, `WV.Click`, redibujo)
- Modify: `LevelMates/LevelMates.toc` (tras `WantedPoster.lua`)
- Create: `tests/bounty_view.test.lua`

La tercera vista de Hermandad → Guerra. `WarView.lua` delega en `ns.BountyView` (`BV`) cuando `WV.view == "bounties"`: filas, cabeceras, texto vacío, tooltip y clic; el botón «Mi lista» pasa a ser «Mostrar: Activas / Reclamaciones / Oro pendiente / Cazadores» y el de la izquierda, «Poner recompensa» (oficiales; el formulario es la tarea 13). Además, en las otras vistas, la fila de un asesino o de una hermandad dice su recompensa, su menú ofrece «Ver el cartel» y, a un oficial sin recompensa puesta, «Poner precio a su cabeza». `Board.lua` no cambia: usa las mismas cinco columnas (`B.WARCOLS`) y los mismos enganches.

- **Activas**: objetivo (con su icono), muertes a la hermandad, recompensa · condiciones · nota, quién la puso, hasta cuándo. Menú: ver el cartel; «Reclamar recompensa (mataste a X)» si tengo una muerte de hace menos de 15 minutos; oficiales: anunciar en el chat, en Discord y retirar (pregunta: Retirar / Cancelar / Retirar y avisar en Discord).
- **Reclamaciones**: las pendientes primero; un miembro solo ve las suyas (y puede retirar una pendiente); un oficial ve todas, acepta (luego pregunta si anunciarlo: chat / No / Discord) o rechaza; de una aceptada, anunciar.
- **Oro pendiente** (oficiales: «Marcar pagado») y **Cazadores** (semana y total).
- La ventana **«Has matado a X. ¿Reclamas la recompensa?»** escucha `LM_BOUNTY_KILL` (Reclamar recompensa / Ahora no).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_view.test.lua`:

```lua
-- Guild > War > Bounties: the active bounties, the claims (officers decide; a member sees their own), the gold owed
-- and the hunters, picked on the view's second button; the rows' menus; the reward on killers' and guilds' rows; the
-- "Claim bounty" box after a kill (spec 2026-12-01-levelmates-war-list-design, decisions 7-10)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, BT, BV, WV, War, C, S, L = ns.Board, ns.Bounty, ns.BountyView, ns.WarView, ns.War, ns.Comm, ns.Sync, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function send(kind, f, by) STUB.Receive("LVLM2", C.Encode(kind, f), "GUILD", by .. "-Testrealm") end
local function rows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry then out[#out + 1] = r end end; return out end
local function row(name) for _, r in ipairs(rows()) do if r.name.text == name then return r end end end
local function click(name) local r = row(name); r.button.scripts.OnClick(r.button, "LeftButton") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", k = 3 })
send("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }, "Luis")
send("wb", STUB.Rec{ id = "b0000001", t = "p", n = "Malo Feo", go = 500, dk = 20, rp = "once", nt = "campea" }, "Luis")
ns.WantedPoster.frame:Hide()
B.Toggle(); B.ShowTab("war")

-- the reward on the killer's row, and the poster from its menu
local r = row("Malo Feo")
assert(r.zone.text:find(string.format(L.BTY_ROW, string.format(L.BTY_GOLD, 500) .. " + " .. string.format(L.BTY_DKP, 20)), 1, true), "the killer's row says the bounty: " .. r.zone.text)
click("Malo Feo")
assert(STUB.MenuEntry(L.BTY_MENU_POSTER) and not STUB.MenuEntry(L.BTY_MENU_POST), "a member: the poster, no posting")
STUB.MenuEntry(L.BTY_MENU_POSTER).cb()
assert(ns.WantedPoster.frame:IsShown() and ns.WantedPoster.id == "b0000001", "the poster")
ns.WantedPoster.frame:Hide()

-- the view: Bounties, active first
WV.viewButton.scripts.OnClick(WV.viewButton)
STUB.MenuEntry(L.BTY_VIEW).cb()
assert(WV.view == "bounties" and B.headText[1].text == L.BTY_COL_TARGET and B.headText[3].text == L.BTY_COL_REWARD, "the bounties' columns")
assert(WV.viewButton.text == string.format(L.BTN_VIEW_FMT, L.BTY_VIEW) and WV.mineButton.text == string.format(L.BTN_SHOW_FMT, L.BTY_SUB_ACTIVE) and not WV.addButton:IsShown(), "a member: the list picker, no Post")
r = row("Malo Feo")
assert(r and r.level.text == "3" and r.zone.text:find("campea", 1, true) and r.zone.text:find(L.BTY_ONCE, 1, true) and r.group.text == "Luis", "the bounty's row")
-- a member's menu: the poster; a kill of mine in the last 15 minutes: claim it here
click("Malo Feo")
assert(STUB.MenuEntry(L.BTY_MENU_POSTER) and not STUB.MenuEntry(L.BTY_WITHDRAW) and not STUB.MenuEntry(string.format(L.BTY_MENU_CLAIM, "Malo Feo")), "no kill, no claim")
local kill = BT.Killed({ n = "Malo Feo", b = "b0000001" })
assert(STUB.lastPopup == "LEVELMATES_BOUNTY_CLAIM" and STUB.lastDialog.data == kill, "the kill's box")
STUB.PressPopup(2)   -- not now
click("Malo Feo")
STUB.MenuEntry(string.format(L.BTY_MENU_CLAIM, "Malo Feo")).cb()
assert(#BT.Claims() == 1 and BT.Claims()[1].hunter == "Tester" and BT.Claims()[1].at == kill.at and kill.claimed, "claimed from the tab")

-- the claims: a member sees their own and may withdraw it
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_CLAIMS).cb()
assert(BV.sub == "claims" and B.headText[1].text == L.BTY_COL_HUNTER, "the claims")
send("wc", STUB.Rec{ id = "b0000001." .. ns.NameKey("Mario") .. ".1", b = "b0000001", n = "Malo Feo", z = "Durotar", at = time() - 60 }, "Mario")
assert(#rows() == 1 and row("Tester").group.text == L.BTY_STATE_WAITING and row("Tester").zone.text == "Malo Feo · Mulgore", "a member sees only their own")
click("Tester")
assert(STUB.MenuEntry(L.BTY_UNCLAIM) and not STUB.MenuEntry(L.BTY_ACCEPT), "mine: withdraw, not decide")
-- an officer sees all, accepts, and is offered to announce it
STUB.iAmOfficer = true; B.Refresh()
assert(#rows() == 2 and WV.addButton:IsShown() and WV.addButton.text == L.BTY_POST_NEW, "an officer: every claim, and Post bounty")
click("Mario")
STUB.MenuEntry(L.BTY_ACCEPT).cb()
local mario = "b0000001." .. ns.NameKey("Mario") .. ".1"
assert(BT.Decision(mario).s == "ok" and STUB.lastPopup == "LEVELMATES_BOUNTY_ANNOUNCE" and STUB.lastDialog.data == mario, "accepted, and the announce box")
STUB.chats = {}
STUB.PressPopup(1)
assert(STUB.chats[1] and STUB.chats[1].chatType == "GUILD", "announced in guild chat from the box")
B.Refresh()
assert(row("Mario").group.text == L.BTY_STATE_OWED and rows()[1].name.text == "Tester", "waiting first; Mario accepted, gold owed")
click("Tester")
STUB.MenuEntry(L.BTY_REJECT).cb()
B.Refresh()
assert(row("Tester").group.text == L.BTY_STATE_NO, "rejected")
STUB.lastMenu = nil
click("Tester")
assert(STUB.lastMenu == nil, "a rejected claim: nothing to do, no empty menu")

-- the gold owed: marked paid
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_OWED).cb()
assert(#rows() == 1 and row("Mario").zone.text == string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, 500), "Malo Feo"), "500 gold owed to Mario")
click("Mario")
STUB.MenuEntry(string.format(L.BTY_MENU_PAID, string.format(L.BTY_GOLD, 500))).cb()
B.Refresh()
assert(#rows() == 0 and B.frame.empty.text == L.BTY_OWED_EMPTY, "paid")
-- the hunters
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_HUNTERS).cb()
assert(#rows() == 1 and row("Mario").level.text == "1" and row("Mario").group.text == "1" and B.headText[2].text == L.BTY_COL_WEEK, "Mario: one this week, one in all")
-- the once bounty is over: the active list is empty
WV.mineButton.scripts.OnClick(WV.mineButton)
STUB.MenuEntry(L.BTY_SUB_ACTIVE).cb()
assert(#rows() == 0 and B.frame.empty.text == L.BTY_EMPTY_OFFICER, "paid once: no longer active")

-- an officer's bounty menu: announce, withdraw (and tell Discord)
send("wb", STUB.Rec{ id = "b0000002", t = "g", n = "Los Rojos", dk = 5, rp = "each", cap = 3 }, "Luis")
ns.WantedPoster.frame:Hide()
B.Refresh()
click("<Los Rojos>")
assert(STUB.MenuEntry(L.BTY_TO_CHAT) and STUB.MenuEntry(L.BTY_TO_DISCORD) and STUB.MenuEntry(L.BTY_WITHDRAW), "an officer's entries")
C_Discord = { IsEnabled = function() return true end }
STUB.MenuEntry(L.BTY_WITHDRAW).cb()
assert(STUB.lastPopup == "LEVELMATES_BOUNTY_WITHDRAW" and STUB.lastDialog.data == "b0000002", "asked first")
STUB.chats = {}
STUB.PressPopup(3)
assert(not BT.Get("b0000002") and STUB.chats[1].chatType == "GUILD_DISCORD" and STUB.chats[1].msg:find(" ev=end ", 1, true), "withdrawn and told to Discord")
-- the guilds view: the reward on the guild's row; an officer may put a price on a guild's head
WV.view = "guilds"; B.Refresh()
click("Los Rojos")
assert(STUB.MenuEntry(L.BTY_MENU_POST) and STUB.MenuEntry(L.WAR_MENU_RETIRE), "an officer: put a price, end the war")
-- every other tab still draws
for _, k in ipairs(B.CONTENT_KEYS) do B.ShowTab(k) end
STUB.iAmOfficer = false
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_view.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_view.test.lua: tests/bounty_view.test.lua:21: the killer's row says the bounty: <Los Rojos> · killed Tester
```

- [ ] **Paso 3: Implementa**

Crea `LevelMates/BountyView.lua`:

```lua
-- BountyView.lua: Guild > War > Bounties (spec 2026-12-01-levelmates-war-list-design, decisions 7-10). Four lists
-- under one view: the active bounties, the claims (officers decide them; a member sees their own), the gold owed and
-- the hunters. WarView hands its rows, headers, clicks and tooltips here while its view is "bounties".
local _, ns = ...
local BV = {}
ns.BountyView = BV
local L, BT, War, WP = ns.L, ns.Bounty, ns.War, ns.WantedPoster
BV.sub = "active"   -- "active" | "claims" | "owed" | "hunters"
BV.SUBS = { "active", "claims", "owed", "hunters" }
local SUB_LABEL = { active = "BTY_SUB_ACTIVE", claims = "BTY_SUB_CLAIMS", owed = "BTY_SUB_OWED", hunters = "BTY_SUB_HUNTERS" }
local I = "Interface\\Icons\\"
BV.ICONS = { claim = I .. "INV_Misc_Bone_HumanSkull_01", owed = I .. "INV_Misc_Coin_01", hunter = I .. "Ability_Hunter_SniperShot" }
function BV.SubLabel(sub) return L[SUB_LABEL[sub or BV.sub]] end

local function found(q, ...)
	if q == "" then return true end
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v:lower():find(q, 1, true) then return true end
	end
	return false
end
-- The rows of the list shown, searched: { kind = "bounty" | "claim" | "owed" | "hunter", e = its entry }.
function BV.Visible(search)
	local q, out, boss = (search or ""):lower(), {}, BT.CanPost()
	if BV.sub == "active" then
		for _, b in ipairs(BT.List()) do if found(q, b.n, b.nt, b.by) then out[#out + 1] = { kind = "bounty", e = b } end end
	elseif BV.sub == "claims" then   -- waiting first, then the decided ones; a member sees their own
		local waiting, decided = {}, {}
		for _, c in ipairs(BT.Claims()) do
			if (boss or c.hunter == ns.Me()) and found(q, c.hunter, c.n, c.z) then table.insert(c.s and decided or waiting, { kind = "claim", e = c }) end
		end
		for _, x in ipairs(decided) do waiting[#waiting + 1] = x end
		out = waiting
	elseif BV.sub == "owed" then
		for _, o in ipairs(BT.Owed()) do if found(q, o.k, o.n, o.by) then out[#out + 1] = { kind = "owed", e = o } end end
	else
		for _, h in ipairs(BT.Hunters()) do if found(q, h.name) then out[#out + 1] = { kind = "hunter", e = h } end end
	end
	return out
end
function BV.Headers()
	if BV.sub == "claims" then return { L.BTY_COL_HUNTER, "", L.BTY_COL_KILL, L.BTY_COL_STATE, L.BTY_COL_WHEN } end
	if BV.sub == "owed" then return { L.BTY_COL_HUNTER, "", L.BTY_COL_OWED, L.BTY_COL_ACCEPTED_BY, L.BTY_COL_WHEN } end
	if BV.sub == "hunters" then return { L.BTY_COL_HUNTER, L.BTY_COL_WEEK, "", L.BTY_COL_TOTAL, "" } end
	return { L.BTY_COL_TARGET, L.WAR_COL_KILLS, L.BTY_COL_REWARD, L.BTY_COL_BY, L.BTY_COL_UNTIL }
end
function BV.EmptyText()
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
	if BV.sub == "claims" then return L.BTY_CLAIMS_EMPTY end
	if BV.sub == "owed" then return L.BTY_OWED_EMPTY end
	if BV.sub == "hunters" then return L.BTY_HUNTERS_EMPTY end
	return BT.CanPost() and L.BTY_EMPTY_OFFICER or L.BTY_EMPTY
end

local function joined(...)
	local out = {}
	for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "string" and v ~= "" then out[#out + 1] = v end end
	return table.concat(out, " · ")
end
local function setIcon(r, tex, trim)
	r.icon:SetTexture(tex)
	if trim then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else r.icon:SetTexCoord(0, 1, 0, 1) end
	r.icon:SetDesaturated(false); r.icon:Show()
end
function BV.State(c)
	if c.s == "ok" then return (c.go or 0) > 0 and c.pd ~= 1 and L.BTY_STATE_OWED or L.BTY_STATE_OK end
	if c.s == "no" then return L.BTY_STATE_NO end
	return L.BTY_STATE_WAITING
end
-- The page's rows, on Board's row widgets (icon, name, level, zone, group, xph).
function BV.Fill(rows, list)
	local B = ns.Board
	for i, r in ipairs(rows) do
		B.ClearRow(r)
		local item = list[i]
		r.button.warEntry = item
		if item then
			local e = item.e
			for _, col in ipairs({ r.name, r.level, r.zone, r.group, r.xph }) do col:SetTextColor(ns.Skin.Ink(1, 1, 1)) end
			if item.kind == "bounty" then
				local facts = WP.Facts(e)
				if e.t == "g" then setIcon(r, WP.SWORDS, true)
				else
					if facts.class then B.SetClassIcon(r.icon, facts.class); r.icon:SetDesaturated(false) end
					if not facts.class or not r.icon:IsShown() then setIcon(r, WP.SKULL, false) end
				end
				r.name:SetText(e.t == "g" and ("<" .. e.n .. ">") or e.n); r.name:SetTextColor(1, 0.35, 0.3)
				r.level:SetText(facts.kills and string.format("%d", facts.kills) or "")
				r.zone:SetText(joined(BT.RewardText(e), BT.TermsText(e), e.nt))
				r.group:SetText(e.by or "")
				r.xph:SetText(BT.NoDate(e) and L.BTY_NO_DATE_SHORT or date("%d/%m", e.e))
			elseif item.kind == "claim" then
				setIcon(r, BV.ICONS.claim, true)
				r.name:SetText(e.hunter)
				r.zone:SetText(joined(e.n, e.z))
				r.group:SetText(BV.State(e))
				r.xph:SetText(ns.Journal.Short(math.max(0, time() - e.at)))
			elseif item.kind == "owed" then
				setIcon(r, BV.ICONS.owed, true)
				r.name:SetText(e.k)
				r.zone:SetText(string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, e.go), e.n))
				r.group:SetText(e.by or "")
				r.xph:SetText(date("%d/%m", e.at))
			else
				setIcon(r, BV.ICONS.hunter, true)
				r.name:SetText(e.name)
				r.level:SetText(string.format("%d", e.week))
				r.group:SetText(string.format("%d", e.total))
			end
			r.button:Show(); B.RowBg(r, i, false)
		end
	end
end

-- A row's tooltip.
function BV.Tooltip(owner, item)
	local e = item.e
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	if item.kind == "bounty" then
		GameTooltip:AddLine(e.n, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_REWARD, BT.RewardText(e)), 1, 1, 1)
		GameTooltip:AddLine(BT.TermsText(e) .. " · " .. BT.UntilText(e), 1, 1, 1)
		if e.nt then GameTooltip:AddLine(e.nt, 1, 1, 1, true) end
		GameTooltip:AddLine(string.format(L.BTY_POSTED_BY, e.by), 0.8, 0.8, 0.8)
	elseif item.kind == "claim" then
		GameTooltip:AddLine(e.hunter, 1, 0.82, 0)
		GameTooltip:AddLine(joined(e.n, e.z, date("%d/%m %H:%M", e.at)), 1, 1, 1)
		GameTooltip:AddLine(BV.State(e) .. (e.by and (" · " .. e.by) or ""), 0.8, 0.8, 0.8)
	elseif item.kind == "owed" then
		GameTooltip:AddLine(e.k, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_OWED_ROW, string.format(L.BTY_GOLD, e.go), e.n), 1, 1, 1)
	else
		GameTooltip:AddLine(e.name, 1, 0.82, 0)
		GameTooltip:AddLine(string.format(L.BTY_TT_HUNTER, e.week, e.total), 1, 1, 1)
	end
	GameTooltip:Show()
end

-- After an officer accepts: say it in guild chat (first button) or in Discord (third), from the click.
function BV.AskAnnounce(claimId)
	local d = BT.Decision(claimId)
	if not d then return end
	StaticPopupDialogs.LEVELMATES_BOUNTY_ANNOUNCE = StaticPopupDialogs.LEVELMATES_BOUNTY_ANNOUNCE or {
		text = L.BTY_ANNOUNCE_ASK, button1 = L.BTY_TO_CHAT, button2 = L.WAR_NO, button3 = L.BTY_TO_DISCORD, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, id) WP.AnnounceClaim(id, "chat") end,
		OnAlt = function(_, id) WP.AnnounceClaim(id, "discord") end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_ANNOUNCE", d.k, BT.RewardText(d), claimId)
end
-- An officer withdraws a bounty: just that (first button), or also says it in Discord (third).
function BV.AskWithdraw(b)
	StaticPopupDialogs.LEVELMATES_BOUNTY_WITHDRAW = StaticPopupDialogs.LEVELMATES_BOUNTY_WITHDRAW or {
		text = L.BTY_WITHDRAW_ASK, button1 = L.BTY_WITHDRAW, button2 = CANCEL, button3 = L.BTY_WITHDRAW_DISCORD, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, id) if BT.Withdraw(id) then ns.Say(L.BTY_WITHDRAWN) end end,
		OnAlt = function(_, id) if WP.WithdrawToDiscord(id) then ns.Say(L.BTY_WITHDRAWN) end end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_WITHDRAW", b.n, nil, b.id)
end
-- A row's click: what can be done with it (each entry from a click).
function BV.Click(item, owner)
	local e, boss = item.e, BT.CanPost()
	if item.kind == "hunter" then return end
	if (item.kind == "owed" and not boss) or (item.kind == "claim" and (e.s == "no" or (not boss and (e.s or e.hunter ~= ns.Me())))) then return end   -- nothing to do: no empty menu
	MenuUtil.CreateContextMenu(owner, function(_, root)
		if item.kind == "bounty" then
			root:CreateTitle(e.n)
			root:CreateButton(L.BTY_MENU_POSTER, function() WP.Show(e.id) end)
			local kill = BT.KillFor(e.id)
			if kill then root:CreateButton(string.format(L.BTY_MENU_CLAIM, kill.n), function() BT.Claim(kill) end) end
			if boss then
				root:CreateButton(L.BTY_TO_CHAT, function() WP.AnnounceBounty(e.id, "chat") end)
				root:CreateButton(L.BTY_TO_DISCORD, function() WP.AnnounceBounty(e.id, "discord") end)
				root:CreateButton(L.BTY_WITHDRAW, function() BV.AskWithdraw(e) end)
			end
		elseif item.kind == "claim" then
			root:CreateTitle(e.hunter .. " · " .. e.n)
			if boss and not e.s then
				root:CreateButton(L.BTY_ACCEPT, function() if BT.Accept(e.id) then BV.AskAnnounce(e.id) end end)
				root:CreateButton(L.BTY_REJECT, function() if BT.Reject(e.id) then ns.Say(L.BTY_REJECTED, e.hunter) end end)
			elseif boss and e.s == "ok" then
				root:CreateButton(L.BTY_TO_CHAT, function() WP.AnnounceClaim(e.id, "chat") end)
				root:CreateButton(L.BTY_TO_DISCORD, function() WP.AnnounceClaim(e.id, "discord") end)
			end
			if not e.s and e.hunter == ns.Me() then root:CreateButton(L.BTY_UNCLAIM, function() BT.Unclaim(e.id) end) end
		else
			root:CreateTitle(e.k)
			root:CreateButton(string.format(L.BTY_MENU_PAID, string.format(L.BTY_GOLD, e.go)), function() if BT.MarkPaid(e.id) then ns.Say(L.BTY_PAID, e.k) end end)
		end
	end)
end
-- The view's own picker (on WarView's "My list" button): which of the four lists.
function BV.PickSub(owner)
	local options = {}
	for _, sub in ipairs(BV.SUBS) do options[#options + 1] = { value = sub, label = BV.SubLabel(sub) } end
	ns.Widgets.PickMenu(owner, L.BTN_SHOW_TITLE, options, BV.sub, function(v) BV.sub = v; ns.Board.warPage = 1; ns.Board.Refresh() end)
end

------------------------------------------------------------------ the claim box
-- My target, with a bounty, died while I was fighting (Bounty.lua): "Claim bounty" or "Not now" (then from the tab,
-- for 15 minutes).
function BV.AskClaim(kill, b)
	if type(kill) ~= "table" or type(b) ~= "table" then return end
	StaticPopupDialogs.LEVELMATES_BOUNTY_CLAIM = StaticPopupDialogs.LEVELMATES_BOUNTY_CLAIM or {
		text = L.BTY_CLAIM_ASK, button1 = L.BTY_CLAIM, button2 = L.BTY_LATER, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(_, data) BT.Claim(data) end,
	}
	StaticPopup_Show("LEVELMATES_BOUNTY_CLAIM", kill.n, BT.RewardText(b), kill)
end
ns.On("LM_BOUNTY_KILL", BV.AskClaim)
```

En `LevelMates/WarView.lua` (línea 1), busca:

```lua
-- WarView.lua: Guild > War (spec 2026-12-01-levelmates-war-list-design, decision 10). Two views: the guild's killers
-- (with "My list" for my own) and the guilds at war. Board.lua draws the rows through WV.Visible, WV.Headers, WV.Fill
-- and WV.EmptyText, builds WV's buttons (WV.Build) and shows them from its RefreshTabs (WV.RefreshButtons).
```

y sustitúyelo por:

```lua
-- WarView.lua: Guild > War (spec 2026-12-01-levelmates-war-list-design, decision 10). Three views: the guild's killers
-- (with "My list" for my own), the guilds at war and the bounties (BountyView.lua draws that one). Board.lua draws the
-- rows through WV.Visible, WV.Headers, WV.Fill and WV.EmptyText, builds WV's buttons (WV.Build) and shows them from its
-- RefreshTabs (WV.RefreshButtons).
```

En `LevelMates/WarView.lua` (línea 9), busca:

```lua
WV.view, WV.mine = "killers", false   -- "killers" | "guilds"; my own list in place of the guild's killers
```

y sustitúyelo por:

```lua
WV.view, WV.mine = "killers", false   -- "killers" | "guilds" | "bounties"; my own list in place of the guild's killers
```

En `LevelMates/WarView.lua` (línea 23), busca:

```lua
function WV.Visible(search)
	local q, out = (search or ""):lower(), {}
```

y sustitúyelo por:

```lua
function WV.Visible(search)
	if WV.view == "bounties" then return ns.BountyView.Visible(search) end
	local q, out = (search or ""):lower(), {}
```

En `LevelMates/WarView.lua` (línea 35), busca:

```lua
function WV.Headers()
	if WV.view == "guilds" then return { L.WAR_COL_GUILD, "", L.COL_NOTE, L.WAR_COL_BY, L.WAR_COL_SINCE } end
```

y sustitúyelo por:

```lua
function WV.Headers()
	if WV.view == "bounties" then return ns.BountyView.Headers() end
	if WV.view == "guilds" then return { L.WAR_COL_GUILD, "", L.COL_NOTE, L.WAR_COL_BY, L.WAR_COL_SINCE } end
```

En `LevelMates/WarView.lua` (línea 41), busca:

```lua
function WV.EmptyText()
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
```

y sustitúyelo por:

```lua
function WV.EmptyText()
	if WV.view == "bounties" then return ns.BountyView.EmptyText() end
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
```

En `LevelMates/WarView.lua` (línea 53), busca:

```lua
local function guildTag(g) return g and ("<" .. g .. ">") or nil end
local function setIcon(r, tex, trim)
```

y sustitúyelo por:

```lua
local function guildTag(g) return g and ("<" .. g .. ">") or nil end
-- "Bounty: 500 gold" on a killer's or a guild's row, when there is one.
local function bounty(b) return b and string.format(L.BTY_ROW, ns.Bounty.RewardText(b)) or nil end
local function setIcon(r, tex, trim)
```

En `LevelMates/WarView.lua` (línea 62), busca:

```lua
function WV.Fill(rows, list)
	local B = ns.Board
```

y sustitúyelo por:

```lua
function WV.Fill(rows, list)
	if WV.view == "bounties" then return ns.BountyView.Fill(rows, list) end
	local B = ns.Board
```

En `LevelMates/WarView.lua` (línea 75), busca:

```lua
				r.zone:SetText(e.nt or "")
```

y sustitúyelo por:

```lua
				r.zone:SetText(joined(bounty(ns.Bounty.For(nil, e.n)), e.nt))
```

En `LevelMates/WarView.lua` (línea 85), busca:

```lua
					r.zone:SetText(joined(guildTag(e.g), string.format(L.WAR_BY, War.Victims(e)), e.nt))
```

y sustitúyelo por:

```lua
					r.zone:SetText(joined(bounty(ns.Bounty.For(e.n, e.g)), guildTag(e.g), string.format(L.WAR_BY, War.Victims(e)), e.nt))
```

En `LevelMates/WarView.lua` (línea 105), busca:

```lua
		W.PickMenu(self, L.BTN_VIEW_TITLE, { { value = "killers", label = L.WAR_VIEW_KILLERS }, { value = "guilds", label = L.WAR_VIEW_GUILDS } }, WV.view,
```

y sustitúyelo por:

```lua
		W.PickMenu(self, L.BTN_VIEW_TITLE, { { value = "killers", label = L.WAR_VIEW_KILLERS }, { value = "guilds", label = L.WAR_VIEW_GUILDS }, { value = "bounties", label = L.BTY_VIEW } }, WV.view,
```

En `LevelMates/WarView.lua` (línea 110), busca:

```lua
	mine:SetScript("OnClick", function() WV.mine = not WV.mine; ns.Board.warPage = 1; ns.Board.Refresh() end)
```

y sustitúyelo por:

```lua
	mine:SetScript("OnClick", function(self)
		if WV.view == "bounties" then ns.BountyView.PickSub(self); return end   -- there: which of its lists
		WV.mine = not WV.mine; ns.Board.warPage = 1; ns.Board.Refresh()
	end)
```

En `LevelMates/WarView.lua` (línea 116), busca:

```lua
	add:SetScript("OnClick", function() if WV.view == "guilds" then WV.AskDeclare() else WV.AskAdd() end end)
```

y sustitúyelo por:

```lua
	add:SetScript("OnClick", function()
		if WV.view == "bounties" then ns.BountyView.AskPost() elseif WV.view == "guilds" then WV.AskDeclare() else WV.AskAdd() end
	end)
```

En `LevelMates/WarView.lua` (línea 124), busca:

```lua
	local guilds = WV.view == "guilds"
```

y sustitúyelo por:

```lua
	local guilds, bounties = WV.view == "guilds", WV.view == "bounties"
```

En `LevelMates/WarView.lua` (línea 126), busca:

```lua
	WV.viewButton:SetText(string.format(L.BTN_VIEW_FMT, guilds and L.WAR_VIEW_GUILDS or L.WAR_VIEW_KILLERS))
```

y sustitúyelo por:

```lua
	WV.viewButton:SetText(string.format(L.BTN_VIEW_FMT, bounties and L.BTY_VIEW or guilds and L.WAR_VIEW_GUILDS or L.WAR_VIEW_KILLERS))
```

En `LevelMates/WarView.lua` (línea 128), busca:

```lua
	WV.mineButton:SetText(WV.mine and L.WAR_GUILD_LIST or L.WAR_MY_LIST)
	WV.addButton:SetShown(shown and (not guilds or War.CanDeclare()))
	WV.addButton:SetText(guilds and L.WAR_DECLARE or L.WAR_ADD)
```

y sustitúyelo por:

```lua
	WV.mineButton:SetText(bounties and string.format(L.BTN_SHOW_FMT, ns.BountyView.SubLabel()) or WV.mine and L.WAR_GUILD_LIST or L.WAR_MY_LIST)
	WV.addButton:SetShown(shown and ((not guilds and not bounties) or War.CanDeclare()))
	WV.addButton:SetText(bounties and L.BTY_POST_NEW or guilds and L.WAR_DECLARE or L.WAR_ADD)
```

En `LevelMates/WarView.lua` (línea 134), busca:

```lua
function WV.Tooltip(owner, item)
	local e = item.e
```

y sustitúyelo por:

```lua
function WV.Tooltip(owner, item)
	if WV.view == "bounties" then return ns.BountyView.Tooltip(owner, item) end
	local e = item.e
```

En `LevelMates/WarView.lua` (línea 146), busca:

```lua
function WV.Click(item, owner)
	local e = item.e
```

y sustitúyelo por:

```lua
function WV.Click(item, owner)
	if WV.view == "bounties" then return ns.BountyView.Click(item, owner) end
	local e = item.e
```

En `LevelMates/WarView.lua` (línea 149), busca:

```lua
	if item.kind == "guild" and not War.CanDeclare() then return end   -- a member can do nothing with a war: no empty menu
```

y sustitúyelo por:

```lua
	local b = item.kind == "guild" and ns.Bounty.For(nil, e.n) or (item.kind == "killer" and ns.Bounty.For(e.n, e.g)) or nil
	if item.kind == "guild" and not War.CanDeclare() and not b then return end   -- a member can do nothing with a war: no empty menu
```

En `LevelMates/WarView.lua` (línea 152), busca:

```lua
		root:CreateTitle(e.n)
		if item.kind == "killer" then
```

y sustitúyelo por:

```lua
		root:CreateTitle(e.n)
		if b then root:CreateButton(L.BTY_MENU_POSTER, function() ns.WantedPoster.Show(b.id) end) end
		if not b and War.CanDeclare() and item.kind ~= "personal" then   -- officers: a bounty on a killer or a guild at war
			root:CreateButton(L.BTY_MENU_POST, function() ns.BountyView.AskPost({ t = item.kind == "guild" and "g" or "p", n = e.n }) end)
		end
		if item.kind == "killer" then
```

En `LevelMates/WarView.lua` (línea 283), busca:

```lua
ns.On("LM_WAR_CHANGED", function() ns.Dirty("war") end)
-- /lm guerra: the tab; /lm guerra apuntar [hermandad] [name][, note]: that name, else my target, else my last killer,
```

y sustitúyelo por:

```lua
ns.On("LM_WAR_CHANGED", function() ns.Dirty("war") end)
ns.On("LM_BOUNTY_CHANGED", function() ns.Dirty("war") end)
-- /lm guerra: the tab; /lm guerra apuntar [hermandad] [name][, note]: that name, else my target, else my last killer,
```

En `LevelMates/LevelMates.toc` (línea 111), busca:

```
WantedPoster.lua
Sim.lua
```

y sustitúyelo por:

```
WantedPoster.lua
BountyView.lua
Sim.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_view.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_view.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_view_actions.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_slash.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_death_ask.test.lua
node tools/run-lua-test.mjs LevelMates tests/board_tabs.test.lua
node tools/run-lua-test.mjs LevelMates tests/board.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_view.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/BountyView.lua LevelMates/LevelMates.toc LevelMates/WarView.lua tests/bounty_view.test.lua
git commit -m "feat(bounty): Guild > War > Bounties with active bounties, claims, gold owed and hunters"
```

### Tarea 13: El formulario de recompensa (`BountyView.lua` 2/2)

**Files:**
- Modify: `LevelMates/BountyView.lua` (al final)
- Create: `tests/bounty_form.test.lua`

El formulario de recompensa, una ventana del libro con: objetivo (asesino u hermandad en guerra, elegido con un desplegable) y nombre; oro; DKP; «Paga: una vez / cada cabeza» con «Máx. al día» (solo con cada cabeza, 3 por defecto); «Termina en: 1 día, 3 días, 1 semana, 2 semanas, 4 semanas, sin fecha» (1 semana por defecto); nota. «Publicar» llama a `BT.Post`: si sale, se cierra (y se abre el cartel); si no, dice por qué y se queda abierto. Se abre vacío desde «Poner recompensa» o con el objetivo escrito desde la fila de un asesino o de una hermandad.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/bounty_form.test.lua`:

```lua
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
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_form.test.lua
```

Falla con:

```
LUA ERROR in tests/bounty_form.test.lua: tests/bounty_form.test.lua:12: attempt to call a nil value (field 'AskPost')
```

- [ ] **Paso 3: Implementa**

Añade al final de `LevelMates/BountyView.lua`:

```lua
------------------------------------------------------------------ the bounty form
-- Officers: "Put a price on their head". The target (a guild killer or a guild at war, written in when it comes from
-- their row), gold and DKP, once or each head (with the daily cap), when it ends and a note.
BV.EXPIRY_LABELS = { [86400] = "BTY_EX_1D", [3 * 86400] = "BTY_EX_3D", [7 * 86400] = "BTY_EX_1W", [14 * 86400] = "BTY_EX_2W", [28 * 86400] = "BTY_EX_4W", [0] = "BTY_EX_NONE" }
local form
local function box(f, label, x, y, w, max)
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y); fs:SetText(label)
	local eb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
	eb:SetSize(w, 22); eb:SetPoint("TOPLEFT", x + 4, y - 16); eb:SetAutoFocus(false); eb:SetMaxLetters(max)
	eb.label = fs
	return eb
end
local function picker(f, label, x, y, w)
	local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	fs:SetPoint("TOPLEFT", x, y); fs:SetText(label)
	local b = ns.Skin.Button(f)
	b:SetSize(w, 22); b:SetPoint("TOPLEFT", x, y - 16)
	return b
end
function BV.FormRefresh()
	form.kind:SetText(form.t == "g" and L.BTY_KIND_GUILD or L.BTY_KIND_PLAYER)
	form.repeats:SetText(form.rp == "each" and L.BTY_RP_EACH or L.BTY_RP_ONCE)
	form.cap:SetShown(form.rp == "each"); form.cap.label:SetShown(form.rp == "each")
	form.expiry:SetText(L[BV.EXPIRY_LABELS[form.ex]])
end
local function buildForm()
	local f = ns.Skin.Window("LevelMatesBountyForm", UIParent)
	form = f
	f:SetSize(360, 300); f:SetFrameStrata("DIALOG")
	ns.Skin.Remember(f, "bountyForm", "CENTER", 0, 80)
	tinsert(UISpecialFrames, "LevelMatesBountyForm")
	if f.TitleText then f.TitleText:SetText(L.BTY_FORM_TITLE) end
	f.kind = picker(f, L.BTY_FORM_KIND, 16, -32, 110)
	f.kind:SetScript("OnClick", function(self)
		ns.Widgets.PickMenu(self, L.BTY_FORM_KIND, { { value = "p", label = L.BTY_KIND_PLAYER }, { value = "g", label = L.BTY_KIND_GUILD } }, f.t,
			function(v) f.t = v; BV.FormRefresh() end)
	end)
	f.name = box(f, L.BTY_FORM_NAME, 136, -32, 200, War.NAME)
	f.gold = box(f, L.BTY_FORM_GOLD, 16, -80, 90, 6)
	f.dkp = box(f, L.BTY_FORM_DKP, 126, -80, 70, 5)
	f.repeats = picker(f, L.BTY_FORM_REPEAT, 16, -128, 150)
	f.repeats:SetScript("OnClick", function(self)
		ns.Widgets.PickMenu(self, L.BTY_FORM_REPEAT, { { value = "once", label = L.BTY_RP_ONCE }, { value = "each", label = L.BTY_RP_EACH } }, f.rp,
			function(v) f.rp = v; BV.FormRefresh() end)
	end)
	f.cap = box(f, L.BTY_FORM_CAP, 186, -128, 50, 2)
	f.expiry = picker(f, L.BTY_FORM_EXPIRY, 16, -176, 150)
	f.expiry:SetScript("OnClick", function(self)
		local options = {}
		for _, ex in ipairs(BT.EXPIRY) do options[#options + 1] = { value = ex, label = L[BV.EXPIRY_LABELS[ex]] } end
		ns.Widgets.PickMenu(self, L.BTY_FORM_EXPIRY, options, f.ex, function(v) f.ex = v; BV.FormRefresh() end)
	end)
	f.note = box(f, L.BTY_FORM_NOTE, 16, -224, 320, War.NOTE)
	local post = ns.Skin.Button(f)
	post:SetSize(120, 22); post:SetPoint("BOTTOM", -66, 12); post:SetText(L.BTY_POST)
	post:SetScript("OnClick", function() BV.PostFromForm() end)
	f.post = post
	local cancel = ns.Skin.Button(f)
	cancel:SetSize(120, 22); cancel:SetPoint("BOTTOM", 66, 12); cancel:SetText(CANCEL)
	cancel:SetScript("OnClick", function() f:Hide() end)
	f:Hide()
end
-- The form, empty or with a target: { t = "p" | "g", n }.
function BV.AskPost(target)
	if not BT.CanPost() then ns.Say(L.BTY_NOT_OFFICER); return end
	if not form then buildForm() end
	target = target or {}
	form.t, form.rp, form.ex = target.t == "g" and "g" or "p", "once", BT.EXPIRY_DEFAULT
	form.name:SetText(target.n or ""); form.gold:SetText(""); form.dkp:SetText(""); form.cap:SetText(tostring(BT.CAP)); form.note:SetText("")
	BV.FormRefresh()
	form:Show()
end
-- The form's "Post": the bounty goes out (its poster opens) and the form closes; a refusal says why and stays.
function BV.PostFromForm()
	local id = BT.Post({ t = form.t, n = form.name:GetText(), go = form.gold:GetText(), dk = form.dkp:GetText(), rp = form.rp,
		cap = form.cap:GetText(), ex = form.ex, nt = form.note:GetText() })
	if id then form:Hide() end
	return id
end
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tools/run-lua-test.mjs LevelMates tests/bounty_form.test.lua
node tools/run-lua-test.mjs LevelMates tests/bounty_view.test.lua
node tools/run-lua-test.mjs LevelMates tests/war_view_actions.test.lua
```

Todas dan `ok …` (la de la tarea: `ok tests/bounty_form.test.lua`).

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/BountyView.lua tests/bounty_form.test.lua
git commit -m "feat(bounty): the bounty form for officers"
```

### Tarea 14: `policy.test.mjs`: en los archivos de la guerra, `ns.SendChat` solo desde un clic

**Files:**
- Modify: `tests/policy.test.mjs`
- Modify: `tests/run-all.mjs`
- Create: `tests/policy_warchat.test.mjs`

`tests/policy.test.mjs` solo vigila `SendChatMessage` (y las invitaciones, susurros…); `ns.SendChat` es el envoltorio de `Core.lua`, que `GuildNotice.lua` usa con un temporizador por una excepción aceptada. Para que «el chat solo con clic» quede vigilado también en las recompensas, en `War*.lua`, `Bounty*.lua` y `WantedPoster.lua` una llamada a `ns.SendChat(` cuenta como acción de clic: tiene que estar en un manejador de clic o bajo el comentario `policy: click paths only`. La prueba con archivos de muestra (`tests/policy_warchat.test.mjs`) va en `tests/run-all.mjs`, junto a la de `DeathRecap`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/policy_warchat.test.mjs`:

```js
// tests/policy_warchat.test.mjs: in the war list's files (War*.lua, Bounty*.lua, WantedPoster.lua) ns.SendChat is
// click-only, as SendChatMessage is everywhere: a bounty's guild chat and Discord lines go out only from a click
// (tests/policy.test.mjs; spec 2026-12-01-levelmates-war-list-design, phase 2). Other files keep their own rules.
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
const fail = (what, got) => { console.error(what, got); process.exit(1); };
const policy = path.resolve('tests/policy.test.mjs');
const run = (dir) => spawnSync('node', [policy, dir], { encoding: 'utf8' });
const fixture = (files) => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'lm-policy-'));
  for (const [name, text] of Object.entries(files)) fs.writeFileSync(path.join(dir, name), text);
  return dir;
};
const timer = 'C_Timer.After(1, function() ns.SendChat("x", "GUILD") end)\n';
const click = 'b:SetScript("OnClick", function() ns.SendChat("x", "GUILD") end)\n';
const marked = '-- policy: click paths only (the poster\'s buttons)\nfunction WP.Say(line)\n\treturn ns.SendChat(line, "GUILD")\nend\n';
const cases = [
  ['Bounty.lua from a timer', { 'Bounty.lua': timer }, 1],
  ['WantedPoster.lua from a timer', { 'WantedPoster.lua': timer }, 1],
  ['BountyView.lua from a timer', { 'BountyView.lua': timer }, 1],
  ['WarWatch.lua from a timer', { 'WarWatch.lua': timer }, 1],
  ['a click handler', { 'WantedPoster.lua': click }, 0],
  ['a function marked as click paths only', { 'WantedPoster.lua': marked }, 0],
  ['another file keeps its own rules', { 'GuildNotice.lua': timer }, 0],
];
const dirs = [];
try {
  for (const [what, files, status] of cases) {
    const dir = fixture(files);
    dirs.push(dir);
    const r = run(dir);
    if (r.status !== status) fail(`${what}: expected exit ${status}, got ${r.status}`, r.stdout + r.stderr);
  }
} finally {
  for (const d of dirs) fs.rmSync(d, { recursive: true, force: true });
}
console.log('ok tests/policy_warchat.test.mjs');
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tests/policy_warchat.test.mjs
```

Falla con:

```
Bounty.lua from a timer: expected exit 1, got 0 ok policy
```

- [ ] **Paso 3: Implementa**

En `tests/policy.test.mjs` (línea 7), busca:

```js
const CLICK_ONLY = /\bpcall\(\s*SendChatMessage\b|\b(SendChatMessage|C_PartyInfo\.InviteUnit|InviteUnit|QuestLogPushQuest|ChatFrameUtil\.SendTell|ChatFrame_SendTell)\s*\(/;
let bad = 0;
```

y sustitúyelo por:

```js
const CLICK_ONLY = /\bpcall\(\s*SendChatMessage\b|\b(SendChatMessage|C_PartyInfo\.InviteUnit|InviteUnit|QuestLogPushQuest|ChatFrameUtil\.SendTell|ChatFrame_SendTell)\s*\(/;
// the war list's own chat (bounties: guild chat and Discord lines) goes through ns.SendChat: in its files that too is
// click-only (spec 2026-12-01, phase 2)
const WAR_FILE = /^(War|Bounty|WantedPoster)[^/]*\.lua$/;
const WAR_CHAT = /\bns\.SendChat\s*\(/;
let bad = 0;
```

En `tests/policy.test.mjs` (línea 19), busca:

```js
    if (CLICK_ONLY.test(line)) {
```

y sustitúyelo por:

```js
    if (CLICK_ONLY.test(line) || (WAR_FILE.test(f) && WAR_CHAT.test(line))) {
```

En `tests/run-all.mjs` (línea 13), busca:

```js
const r2 = spawnSync('node', ['tests/policy_deathrecap.test.mjs'], { stdio: 'inherit' }); if (r2.status) fail++;
process.exit(fail ? 1 : 0);
```

y sustitúyelo por:

```js
const r2 = spawnSync('node', ['tests/policy_deathrecap.test.mjs'], { stdio: 'inherit' }); if (r2.status) fail++;
const r3 = spawnSync('node', ['tests/policy_warchat.test.mjs'], { stdio: 'inherit' }); if (r3.status) fail++;
process.exit(fail ? 1 : 0);
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa, con sus vecinas**

```bash
node tests/policy_warchat.test.mjs
node tests/policy.test.mjs
node tests/policy_deathrecap.test.mjs
```

Todas dan `ok …` (la de la tarea: `ok tests/policy_warchat.test.mjs`).

- [ ] **Paso 5: Commit**

```bash
git add tests/policy.test.mjs tests/policy_warchat.test.mjs tests/run-all.mjs
git commit -m "test(bounty): the policy keeps the war list's guild chat and Discord lines click-only"
```

### Tarea 15: Recompensas entre clientes (prueba de varios clientes)

**Files:**
- Create: `tests/bounty_sync.net.mjs`

Tres clientes (`tools/lua-net.mjs`): Ana (maestra) apunta al asesino y pone 300 oro + 25 DKP; Ben ve la recompensa y el cartel; Ben lo mata en su objetivo peleando, le sale la ventana y reclama; Ana ve la reclamación y la acepta dos veces; Ben tiene 25 DKP una sola vez, 300 oro pendientes, la recompensa (una vez) ya no está y su cabeza sale en el muro de los dos; Cris entra más tarde con Ben desconectado y Ana le pasa la reclamación, la decisión y el apunte (la clasificación ya cuenta a Ben), sin cartel. Esta prueba se escribe con todo ya hecho: confirma, no guía (pasa a la primera).

- [ ] **Paso 1: Escribe la prueba (confirma lo ya hecho)**

`tests/bounty_sync.net.mjs`:

```js
// tests/bounty_sync.net.mjs: an officer's bounty reaches the guild (with its poster), a hunter's claim reaches the
// officers, the accepted DKP is written once and the hunter's head goes on the wall; whoever logs in later gets the
// bounties, claims and decisions (spec 2026-12-01-levelmates-war-list-design, phase 2)
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.leave('Cris'); net.advance(5);
// Ana (guild master) lists the killer and posts 300 gold + 25 DKP, once
net.run('Ana', 'local _, ns = ...; ns.War.AddKiller("Malo Feo", { c = "ROGUE" })');
net.advance(3);
net.run('Ana', 'local _, ns = ...; ns.Bounty.Post({ t = "p", n = "Malo Feo", go = 300, dk = 25, nt = "campea el cruce" })');
net.advance(3);
let got = net.run('Ben', 'local _, ns = ...; local b = ns.Bounty.List()[1]; local f = ns.WantedPoster.frame; return b and (b.n .. "|" .. b.go .. "|" .. b.dk .. "|" .. b.by .. "|" .. tostring(f and f:IsShown())) or ""');
if (got !== 'Malo Feo|300|25|Ana|true') fail('Ben sees:', got);
// Ben kills Malo on his target while fighting, and claims
net.run('Ben', 'STUB.units.target = { name = "Malo", surname = "Feo", player = true }; STUB.Fire("PLAYER_TARGET_CHANGED"); STUB.inCombat = true');
net.advance(1);
net.run('Ben', 'STUB.units.target.dead = true; STUB.inCombat = false');
net.advance(1);
got = net.run('Ben', 'return STUB.lastPopup or ""');
if (got !== 'LEVELMATES_BOUNTY_CLAIM') fail('Ben is offered:', got);
net.run('Ben', 'STUB.PressPopup(1)');
net.advance(3);
got = net.run('Ana', 'local _, ns = ...; local c = ns.Bounty.Claims()[1]; return c and (c.hunter .. "|" .. c.n .. "|" .. tostring(c.s)) or ""');
if (got !== 'Ben|Malo Feo|nil') fail('Ana sees the claim:', got);
// Ana accepts; accepting again writes nothing more
net.run('Ana', 'local _, ns = ...; local id = ns.Bounty.Claims()[1].id; ns.Bounty.Accept(id); ns.Bounty.Accept(id)');
net.advance(3);
got = net.run('Ben', 'local _, ns = ...; local w = ns.Feed.List()[1]; return ns.Loot.Balance("Ben") .. "|" .. #ns.Loot.Ledger("Ben") .. "|" .. #ns.Bounty.List() .. "|" .. ns.Bounty.Owed()[1].go .. "|" .. (w and (w.k .. ":" .. w.who .. ":" .. w.b) or "")');
if (got !== '25|1|0|300|bhd:Ben:Malo Feo') fail('Ben after the decision:', got);
got = net.run('Ana', 'local _, ns = ...; local w; for _, e in ipairs(ns.Feed.List()) do if e.k == "bhd" then w = e end end; return w and (w.who .. ":" .. w.b) or ""');
if (got !== 'Ben:Malo Feo') fail('Ana sees the head on the wall:', got);
// Cris logs in later, with Ben gone: Ana hands the claim and the decision over
net.leave('Ben'); net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(20);
got = net.run('Cris', 'local _, ns = ...; local c = ns.Bounty.Claims()[1]; local h = ns.Bounty.Hunters()[1]; return (c and (c.hunter .. "|" .. tostring(c.s)) or "") .. "|" .. (h and (h.name .. ":" .. h.total) or "") .. "|" .. ns.Loot.Balance("Ben") .. "|" .. tostring(ns.WantedPoster.frame and ns.WantedPoster.frame:IsShown())');
if (got !== 'Ben|ok|Ben:1|25|nil') fail('Cris sees:', got);
console.log('ok tests/bounty_sync.net.mjs');
```

- [ ] **Paso 2: Ejecútala**

```bash
node tests/bounty_sync.net.mjs
```

Pasa a la primera:

```
ok tests/bounty_sync.net.mjs
```

- [ ] **Paso 3: Comprueba**

```bash
node tests/war_sync.net.mjs
```

Todas dan `ok …`.

- [ ] **Paso 4: Commit**

```bash
git add tests/bounty_sync.net.mjs
git commit -m "test(bounty): bounties, claims and decisions reach the guild and late joiners"
```

### Tarea 16: `docs/discord-tag.md` (formato `LMB1`), el spec, README, CHANGELOG y notas del `.toc`

**Files:**
- Modify: `docs/discord-tag.md` (al final)
- Modify: `docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md` (Datos, línea «Discord (fase 2)»)
- Modify: `README.md`
- Modify: `CHANGELOG.md`
- Modify: `LevelMates/LevelMates.toc` (notas)

- **`docs/discord-tag.md`**: un segundo apartado, «LevelMates bot tag: bounties, format LMB1», con quién lo manda, un ejemplo, la tabla de claves (incluidas `cl`, `rp`, `ex`) y en qué puede confiar un bot.
- **El spec**: la línea «Discord (fase 2)» de *Datos* recoge `cl=<reclamación>` (pedido el 2026-12-01: el bot ignora una reclamación anunciada dos veces), `rp` y `ex`.
- **README** (inglés y español): las recompensas en *Lista de guerra*, en *Privacidad* (qué ve la hermandad y la excepción de reclamar: solo si el objetivo está muerto y si estabas en combate) y en *Política*. **CHANGELOG**: una entrada «Unreleased». **Notas del `.toc`**: «a war list with bounties» / «lista de guerra con recompensas».

- [ ] **Paso 1: Implementa**

Añade al final de `docs/discord-tag.md`:

````markdown
# LevelMates bot tag: bounties, format LMB1

**Who sends it:** a guild master or officer, from a click on **Announce in Discord**: on a new bounty (its wanted poster or its row in Guild > War > Bounties), on a claim they accepted, or when they withdraw a bounty (**Withdraw and tell Discord**). Each line comes from that officer's own Discord account (the game's link), to the guild's linked channel. Nothing is sent on its own: an expired bounty sends nothing (the bot ends it by `ex`).

```
[LMB1 id=1a2b3c4d ev=new t=p n=Malo_Feo g=Los_Rojos c=ROGUE go=500 dk=20 by=Santo_Fiämbre rp=each ex=29333333] [Forever Guild] WANTED: Malo Feo · 500 gold + 20 DKP, each head (3 a day at most), until 08/12
```

**Where the tag sits:** first, as in LM1; the whole line is at most 236 bytes and what follows the tag is for people (it may be cut).

## Fields

The tag is `[LMB1` followed by `key=value` pairs separated by spaces, and closes with `]`. Values never contain spaces (shown as `_`), `[`, `]`, `=` or `|`, and are at most 24 bytes (longer names are cut). Keys may come in any order; ignore unknown keys.

| Key | Meaning |
|---|---|
| `id` | The bounty's id, 8 characters. The same in every line about that bounty. |
| `ev` | `new` (posted), `claim` (an officer accepted a claim), `end` (an officer withdrew it). |
| `t` | `p` a player (a killer on the guild's list), `g` a guild at war (any of its members counts). |
| `n` | The player's name (`Name_Surname`), or the guild's name for `t=g`. Turn `_` back into spaces. |
| `g` | The player's guild, when the war list knows it (`t=p` only). |
| `c` | The player's class token (`ROGUE`, `MAGE`…), when known. |
| `go` | Gold paid (whole gold), when the bounty pays gold. |
| `dk` | DKP paid, when the bounty pays DKP. |
| `by` | The officer: who posted it (`new`), accepted the claim (`claim`) or withdrew it (`end`). |
| `k` | The hunter whose claim was accepted (`claim` only). |
| `cl` | The claim's id, at most 24 characters (`claim` only): the same claim announced twice has the same `cl`, so show it once. |
| `rp` | `once` (the first accepted claim ends the bounty) or `each` (each head pays, a daily cap per hunter). |
| `ex` | When the bounty ends, in **minutes since 1970 (UTC)** (`new` only). A bounty "with no date" ends a year after it was posted. |

## What a bot can rely on

- **One card per `id`:** `new` makes it, `claim` adds a head (and ends it when `rp=once`), `end` removes it, and so does reaching `ex`.
- **Missing lines:** an officer may never announce a bounty, or announce it late; a `claim` or `end` may come for an `id` the bot never saw (`rp` and the amounts are on it).
- **Repeated lines:** the same `new` or `claim` may be announced again (another officer, another click): `id` and `cl` tell them apart.
````

En `docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md` (línea 69), busca:

```markdown
- **Discord (fase 2):** formato `[LMB1 id=<recompensa> ev=new|claim|end t=p|g n=<Nombre_Apellido> g=<Hermandad> c=<CLASE> go=<oro> dk=<dkp> by=<oficial> k=<cazador>]` + texto para personas. Mismas reglas que `docs/discord-tag.md` (valores sin espacios —`_`—, sin `[ ] = |`; la línea entera ≤ 236 bytes; la marca primero). Se documenta en `docs/discord-tag.md` como un segundo formato.
```

y sustitúyelo por:

```markdown
- **Discord (fase 2):** formato `[LMB1 id=<recompensa> ev=new|claim|end t=p|g n=<Nombre_Apellido> g=<Hermandad> c=<CLASE> go=<oro> dk=<dkp> by=<oficial> k=<cazador> cl=<reclamación> rp=once|each ex=<fin>]` + texto para personas. `k` y `cl` (el id de la reclamación `wc`, ≤ 24 caracteres, para que el bot no cuente dos veces una reclamación anunciada dos veces) van solo en `ev=claim`; `ex` (fin en minutos desde 1970, UTC) solo en `ev=new`. Mismas reglas que `docs/discord-tag.md` (valores sin espacios —`_`—, sin `[ ] = |`; la línea entera ≤ 236 bytes; la marca primero). Se documenta en `docs/discord-tag.md` como un segundo formato.
```

En `README.md` (línea 66), busca:

```markdown
- **When one is near** (nameplate, target or mouse-over): a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy (each with its switch, Options > Notices > War list). The guild hears where they were seen (with a [Waypoint] link only when whoever saw them has "Share my position" on): one sighting per enemy every 5 minutes, at most 5 of yours every 30 seconds, one per guild at war and zone every 5 minutes for its members who are not listed themselves, none from instances, never from your own list.
```

y sustitúyelo por:

```markdown
- **When one is near** (nameplate, target or mouse-over): a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy (each with its switch, Options > Notices > War list). The guild hears where they were seen (with a [Waypoint] link only when whoever saw them has "Share my position" on): one sighting per enemy every 5 minutes, at most 5 of yours every 30 seconds, one per guild at war and zone every 5 minutes for its members who are not listed themselves, none from instances, never from your own list.
- **Bounties** (Guild > War > Bounties): the guild master and officers put a price on a listed killer's head or on a guild at war (any member counts): gold and/or DKP, once or for each head (a daily cap per hunter), ending in 1 day to 4 weeks or with no date. Everyone online gets a **wanted poster** (Options > Notices > "Show wanted posters" turns that off; the tab always opens it). Kill one while they are your target and you were fighting in the last 10 seconds and you are offered **Claim bounty** (also from the tab for 15 minutes); an officer accepts or rejects it. Accepted DKP goes to the loot book once; accepted gold is owed until an officer marks it paid (the addon never moves gold). Officers announce a bounty or a claimed head in guild chat or in the guild's Discord channel with a click ([bot format](docs/discord-tag.md)). The tab also lists the claims, the gold owed and the hunters (heads this week and in all).
```

En `README.md` (línea 83), busca:

```markdown
- **The war list**: the killers you add to the guild's list (name, class, guild, how many times they killed you, the zone and your note) go to the guild; while "Appear on the board" is on, so do your sightings of an enemy on the guild's lists (their name, the zone and, only with "Share my position" on, your position); your own list never leaves your computer. To know who killed you, LevelMates reads the game's death recap once, half a second after you die: never in battlegrounds or arenas, never during a fight, never for anything else. It is the one written exception to "no combat data" (Options > Notices > "Ask about my killer" turns the question off). A killer already on the guild's list counts one more death on your record by itself only while Options > Share > "My deaths on the wall" is on; with it off nothing goes to the guild: you get a chat line ("X killed you again") and your own list counts the death if they are on it.
```

y sustitúyelo por:

```markdown
- **The war list**: the killers you add to the guild's list (name, class, guild, how many times they killed you, the zone and your note) go to the guild; while "Appear on the board" is on, so do your sightings of an enemy on the guild's lists (their name, the zone and, only with "Share my position" on, your position); your own list never leaves your computer. To know who killed you, LevelMates reads the game's death recap once, half a second after you die: never in battlegrounds or arenas, never during a fight, never for anything else. It is the one written exception to "no combat data" (Options > Notices > "Ask about my killer" turns the question off). A killer already on the guild's list counts one more death on your record by itself only while Options > Share > "My deaths on the wall" is on; with it off nothing goes to the guild: you get a chat line ("X killed you again") and your own list counts the death if they are on it.
- **Bounties**: a claim tells the guild the enemy you killed, the zone and when. To offer it, LevelMates only looks at whether your target is dead and whether you were in combat (the game's basic unit state, never the combat log), while your target is an enemy with a bounty; the officer who accepts it is the proof. Officers' bounties and decisions (who was paid, what is owed) are seen by the whole guild.
```

En `README.md` (línea 94), busca:

```markdown
Addon messages only, to your own guild. No combat data, ever, with one written exception: after you die, the game's death recap is read once to offer adding your killer to the war list (see Privacy). Inviting, whispering, chatting, posting to public channels and to the guild's Discord channel happen only when you click, never on their own. Messages are small, validated and rate-limited, and nothing is sent while the game restricts addon chat.
```

y sustitúyelo por:

```markdown
Addon messages only, to your own guild. No combat data, ever, with one written exception: after you die, the game's death recap is read once to offer adding your killer to the war list, and a bounty claim looks only at whether your target is dead and you were in combat (see Privacy). Inviting, whispering, chatting, posting to public channels and to the guild's Discord channel happen only when you click, never on their own. Messages are small, validated and rate-limited, and nothing is sent while the game restricts addon chat.
```

En `README.md` (línea 181), busca:

```markdown
- **Cuando hay uno cerca** (placa de nombre, objetivo o ratón): una calavera sobre su placa (espadas cruzadas si es de una hermandad en guerra), un aviso en pantalla, el sonido de aviso de banda y una línea en el chat con la nota, una vez cada 5 minutos por enemigo (cada cosa con su interruptor, Opciones > Avisos > Lista de guerra). La hermandad se entera de dónde lo han visto (con un enlace [Ruta] solo si quien lo vio tiene «Compartir mi posición» encendido): un avistamiento por enemigo cada 5 minutos, como mucho 5 tuyos cada 30 segundos, uno por hermandad en guerra y zona cada 5 minutos para sus miembros que no están apuntados, ninguno desde instancias, nunca de tu lista personal.
```

y sustitúyelo por:

```markdown
- **Cuando hay uno cerca** (placa de nombre, objetivo o ratón): una calavera sobre su placa (espadas cruzadas si es de una hermandad en guerra), un aviso en pantalla, el sonido de aviso de banda y una línea en el chat con la nota, una vez cada 5 minutos por enemigo (cada cosa con su interruptor, Opciones > Avisos > Lista de guerra). La hermandad se entera de dónde lo han visto (con un enlace [Ruta] solo si quien lo vio tiene «Compartir mi posición» encendido): un avistamiento por enemigo cada 5 minutos, como mucho 5 tuyos cada 30 segundos, uno por hermandad en guerra y zona cada 5 minutos para sus miembros que no están apuntados, ninguno desde instancias, nunca de tu lista personal.
- **Recompensas** (Hermandad > Guerra > Recompensas): el maestro y los oficiales ponen precio a la cabeza de un asesino apuntado o de una hermandad en guerra (cualquier miembro cuenta): oro y/o DKP, una vez o por cada cabeza (con un máximo al día por cazador), con fin de 1 día a 4 semanas o sin fecha. A todos los conectados les sale un **cartel de SE BUSCA** (Opciones > Avisos > «Mostrar carteles de se busca» lo quita; la pestaña siempre lo abre). Si matas a uno mientras es tu objetivo y estabas en combate en los 10 segundos anteriores, se te ofrece **Reclamar recompensa** (también desde la pestaña durante 15 minutos); un oficial la acepta o la rechaza. Los DKP aceptados van al libro de botín una sola vez; el oro aceptado queda pendiente hasta que un oficial lo marca pagado (el addon nunca mueve oro). Los oficiales anuncian una recompensa o una cabeza cobrada en el chat de la hermandad o en su canal de Discord con un clic ([formato para el bot](docs/discord-tag.md)). La pestaña lista también las reclamaciones, el oro pendiente y los cazadores (cabezas de la semana y en total).
```

En `README.md` (línea 198), busca:

```markdown
- **La lista de guerra**: los asesinos que apuntas en la lista de la hermandad (nombre, clase, hermandad, cuántas veces te han matado, la zona y tu nota) van a la hermandad; mientras «Aparecer en el tablón» esté encendido, también tus avistamientos de un enemigo de las listas de la hermandad (su nombre, la zona y, solo con «Compartir mi posición» encendido, tu posición); tu lista personal nunca sale de tu ordenador. Para saber quién te ha matado, LevelMates lee el resumen de muerte del juego una vez, medio segundo después de morir: nunca en campos de batalla ni arenas, nunca durante el combate, nunca para otra cosa. Es la única excepción escrita a «nada de combate» (Opciones > Avisos > «Preguntar por mi asesino» quita la pregunta). Un asesino que ya está en la lista de la hermandad suma solo una muerte a tu registro únicamente mientras Opciones > Compartir > «Mis muertes en el muro» está encendido; si está apagado no va nada a la hermandad: te sale una línea en el chat («X te ha vuelto a matar») y tu lista personal suma la muerte si está en ella.
```

y sustitúyelo por:

```markdown
- **La lista de guerra**: los asesinos que apuntas en la lista de la hermandad (nombre, clase, hermandad, cuántas veces te han matado, la zona y tu nota) van a la hermandad; mientras «Aparecer en el tablón» esté encendido, también tus avistamientos de un enemigo de las listas de la hermandad (su nombre, la zona y, solo con «Compartir mi posición» encendido, tu posición); tu lista personal nunca sale de tu ordenador. Para saber quién te ha matado, LevelMates lee el resumen de muerte del juego una vez, medio segundo después de morir: nunca en campos de batalla ni arenas, nunca durante el combate, nunca para otra cosa. Es la única excepción escrita a «nada de combate» (Opciones > Avisos > «Preguntar por mi asesino» quita la pregunta). Un asesino que ya está en la lista de la hermandad suma solo una muerte a tu registro únicamente mientras Opciones > Compartir > «Mis muertes en el muro» está encendido; si está apagado no va nada a la hermandad: te sale una línea en el chat («X te ha vuelto a matar») y tu lista personal suma la muerte si está en ella.
- **Recompensas**: una reclamación cuenta a la hermandad el enemigo que mataste, la zona y cuándo. Para ofrecerla, LevelMates solo mira si tu objetivo está muerto y si estabas en combate (el estado básico de las unidades, nunca el registro de combate), mientras tu objetivo es un enemigo con recompensa; la prueba la da el oficial que la acepta. Las recompensas y decisiones de los oficiales (a quién se pagó, qué se debe) las ve toda la hermandad.
```

En `README.md` (línea 209), busca:

```markdown
Solo mensajes de addon, a tu propia hermandad. Nada de combate, nunca, con una excepción escrita: después de morir se lee una vez el resumen de muerte del juego para proponerte apuntar a tu asesino en la lista de guerra (ver Privacidad). Invitar, susurrar, escribir en el chat y publicar en canales públicos o en el Discord de la hermandad ocurre solo cuando haces clic, nunca por su cuenta. Los mensajes son pequeños, validados y con límite de ritmo, y no se envía nada mientras el juego restringe el chat de addons.
```

y sustitúyelo por:

```markdown
Solo mensajes de addon, a tu propia hermandad. Nada de combate, nunca, con una excepción escrita: después de morir se lee una vez el resumen de muerte del juego para proponerte apuntar a tu asesino en la lista de guerra, y una reclamación de recompensa solo mira si tu objetivo está muerto y si estabas en combate (ver Privacidad). Invitar, susurrar, escribir en el chat y publicar en canales públicos o en el Discord de la hermandad ocurre solo cuando haces clic, nunca por su cuenta. Los mensajes son pequeños, validados y con límite de ritmo, y no se envía nada mientras el juego restringe el chat de addons.
```

En `CHANGELOG.md` (línea 1), busca:

```markdown
# Changelog
```

y sustitúyelo por:

```markdown
# Changelog

## Unreleased

- **Bounties** (Guild > War > Bounties): the guild master and officers put a price on a listed killer's head or on a guild at war: gold and/or DKP, once or each head (with a daily cap per hunter), ending in 1 day to 4 weeks or with no date. A **wanted poster** shows to everyone online (Options > Notices > "Show wanted posters"); notices and sightings of that enemy say the reward.
- **Claim bounty**: kill an enemy with a bounty while they are your target and you were fighting in the last 10 seconds (only your target's death and your combat flag are looked at, never the combat log), and claim it then or from the tab for 15 minutes. Officers accept or reject: accepted DKP goes to the loot book once, accepted gold is owed until marked paid (the addon never moves gold). The tab lists the claims, the gold owed and the hunters; the wall says who put a price on a head and who claimed it.
- **Announce it**: officers say a bounty or a claimed head in guild chat (the poster in a few lines) or in the guild's Discord channel with a `[LMB1 ...]` line for a bot (docs/discord-tag.md), each from a click.
```

En `LevelMates/LevelMates.toc` (línea 3), busca:

```
## Notes: Your guild in one book: who is online and where, dungeon groups and meetups, guild chat with history, raid loot (points, awards, live sessions), builds and macros for your class, goals, wishlist and giveaways, professions, a guild wall, rares, a war list and help.|nAddon messages to your guild only. Nothing from combat, save who killed you.
## Notes-esES: Tu hermandad en un libro: quién está conectado y dónde, grupos y quedadas de mazmorra, chat de hermandad con historial, botín de banda (puntos, asignaciones, sesiones en vivo), builds y macros de tu clase, metas, deseos y regalos, oficios, muro, raros, lista de guerra y ayuda.|nSolo mensajes de addon a tu hermandad. Nada de combate, salvo quién te mató.
```

y sustitúyelo por:

```
## Notes: Your guild in one book: who is online and where, dungeon groups and meetups, guild chat with history, raid loot (points, awards, live sessions), builds and macros for your class, goals, wishlist and giveaways, professions, a guild wall, rares, a war list with bounties and help.|nAddon messages to your guild only. Nothing from combat, save who killed you.
## Notes-esES: Tu hermandad en un libro: quién está conectado y dónde, grupos y quedadas de mazmorra, chat de hermandad con historial, botín de banda (puntos, asignaciones, sesiones en vivo), builds y macros de tu clase, metas, deseos y regalos, oficios, muro, raros, lista de guerra con recompensas y ayuda.|nSolo mensajes de addon a tu hermandad. Nada de combate, salvo quién te mató.
```

- [ ] **Paso 2: Comprueba**

```bash
grep -c "LMB1" docs/discord-tag.md
grep -n "cl=<reclamación>" docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md
grep -c "Bounties\|Recompensas" README.md
head -8 CHANGELOG.md
node tests/policy.test.mjs
node tools/run-lua-test.mjs LevelMates tests/war_core.test.lua
```

`LMB1` aparece varias veces en `docs/discord-tag.md`, el spec tiene `cl=<reclamación>`, el README nombra las recompensas en sus dos mitades, el CHANGELOG empieza por «Unreleased» con las tres entradas, la política da `ok policy` y la prueba `ok tests/war_core.test.lua` (el `.toc` sigue cargando).

- [ ] **Paso 3: Commit**

```bash
git add CHANGELOG.md LevelMates/LevelMates.toc README.md docs/discord-tag.md docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md
git commit -m "docs(bounty): LMB1 bot format, bounties in the README and changelog, addon notes"
```

### Tarea 17: Verificación final

**Files:** ninguno.

- [ ] **Paso 1: La suite completa**

```bash
npm test
```

Todo `ok …`, también `ok tests/bounty_sync.net.mjs`, `ok tests/war_sync.net.mjs`, `ok policy`, `ok tests/policy_deathrecap.test.mjs` y `ok tests/policy_warchat.test.mjs`; código de salida 0. (Comprobado sobre la copia donde se aplicó este plan, 2026-12-01: los 98 archivos Lua pasan la comprobación de sintaxis, las 295 pruebas `.test.lua`/`.net.mjs` y las tres pruebas de política dan `ok`, código de salida 0, unos 15 minutos.)

- [ ] **Paso 2: Lo que queda en la rama**

```bash
git status --short
git log --oneline -17
grep -n "^Bounty\|^WantedPoster\|^BountyView" LevelMates/LevelMates.toc
grep -rn "COMBAT_LOG\|UNIT_AURA\|UNIT_SPELLCAST\|C_UnitAuras" LevelMates/Bounty*.lua LevelMates/WantedPoster.lua   # nada
grep -rn "UnitIsDead\|UnitAffectingCombat" LevelMates/Bounty*.lua LevelMates/WantedPoster.lua   # solo los dos pcall de Bounty.lua
grep -rn "SendChatMessage" LevelMates/Bounty*.lua LevelMates/WantedPoster.lua   # nada: todo va por ns.SendChat desde un clic
```

Árbol limpio, 16 commits nuevos encima del del plan, los tres archivos en el `.toc` tras `WarView.lua` (en ese orden), ninguna API de combate y solo las dos lecturas de estado de `Bounty.lua`. **No hagas push**: avisa de que la fase 2 está lista para las pruebas en el juego (abajo).

## Spec coverage

| Punto del spec (fase 2) | Tarea |
|---|---|
| Decisión 6: recompensas solo de maestro y oficiales, sobre un asesino o una hermandad en guerra (cualquier miembro cuenta) | 6, 13 |
| Oro, DKP o los dos, con cantidad; una vez o cada cabeza con máximo al día (3 por defecto); caducidad 1 día–4 semanas o sin fecha | 6, 7, 8, 13 |
| Decisión 7: «Reclamar recompensa» si muere en tu objetivo y estabas en combate en los 10 s anteriores; también desde la pestaña 15 minutos | 7, 12 |
| Solo `UnitIsDead("target")` y `UnitAffectingCombat("player")`; nada del registro de combate | 7, 14, 17 |
| La reclamación llega a los oficiales; aceptan o rechazan | 6, 8, 12 |
| Aceptar con DKP: `LT.Post(…, "adj", …, { operation = idReclamación })`, nunca dos veces | 3, 8, 15 |
| Aceptar con oro: «oro pendiente de pagar a X», el oficial lo marca pagado; el addon nunca mueve oro | 8, 12 |
| Decisión 8: cartel de SE BUSCA (icono de clase, nombre, hermandad, muertes, recompensa, nota, última vez visto) a todos los conectados; opción para apagarlo; siempre desde la pestaña | 4, 11, 12 |
| «Anunciar en el chat» (3–4 líneas) al poner una recompensa y al aceptar un cobro, solo con clic | 10, 11, 12, 14 |
| «Anunciar en Discord»: `[LMB1 …]` al canal enlazado, ≤ 236 bytes, valores limpios, con `cl=` en `ev=claim`; `ev=end` al retirar | 10, 12, 16 |
| Muro: «puso precio a la cabeza de X» (`bty`) y «cobró la cabeza de X» (`bhd`) | 5, 6, 8, 15 |
| Decisión 9: cazadores, cabezas aceptadas de la semana y en total | 8, 12 |
| Decisión 10: vista Recompensas (activas, reclamaciones pendientes para oficiales, oro pendiente, cazadores); recompensa en Asesinos y Hermandades | 12 |
| Avisos al verlo: la línea dice la recompensa si la hay (también los avistamientos, sin tocar `ws`) | 9 |
| Datos: `wb` (oficiales, id aleatorio de 8, `t n go dk rp cap nt`, hasta su caducidad, máx. 1 año) | 6 |
| Datos: `wc` (el cazador, id `idRecompensa.NameKey(cazador).n`, `b n z at`, 30 días) | 6, 7 |
| Datos: `wa` (oficiales, id de la reclamación, `s pd lk`, 365 días) | 6, 8 |
| Datos: muro `bty`/`bhd`; las versiones antiguas las descartan | 5 |
| Datos: formato `[LMB1 …]` documentado como segundo formato en `docs/discord-tag.md` | 16 |
| Piezas: `Bounty.lua`, `WantedPoster.lua`, la vista de `WarView` (aquí `BountyView.lua`), Opciones: cartel automático | 4, 6–8, 10–13 |
| Qué puede fallar: mensajes perdidos (los registros llegan con la puesta al día) | 15 |
| Qué puede fallar: un miembro intenta poner recompensas o aprobar → rechazado al recibir | 6 |
| Qué puede fallar: dos oficiales aprueban la misma reclamación → gana la última decisión, el DKP no se repite | 3, 8 |
| Qué puede fallar: chat o Discord bloqueados → el botón avisa, nunca se reintenta | 10 |
| Pruebas: reglas de cobro, DKP idempotente, oro pendiente/pagado, formato `[LMB1]` | 3, 7, 8, 10 |
| Textos en inglés y español | 2 |
| README (Privacidad: la reclamación y lo que ve la hermandad; Política), CHANGELOG | 16 |

Fuera de este plan: el bot `levelmates-bot` (`src/bounty-tag.js`, la tarjeta en `#se-busca`), con su propio plan y sus pruebas (`node --test`).

## In-game checks

Antes de dar la fase 2 por buena (spec, «Pruebas en el juego», punto 5), con dos personajes de la hermandad conectados (un oficial y un miembro) y un enemigo de otra facción apuntado en la lista:

1. **Poner una recompensa** desde la fila del asesino → al miembro le sale el cartel de SE BUSCA (legible sobre pergamino, con el icono de su clase); con «Mostrar carteles de se busca» apagado, no sale, y se abre desde la pestaña.
2. **Anunciarla en el chat** → 3–4 líneas en el chat de la hermandad. **En Discord** → la línea `[LMB1 … ev=new …]` llega al canal enlazado (con el bot, la tarjeta en `#se-busca`). *(Comprueba que el envío a `GUILD_DISCORD` desde el botón del cartel no se bloquea; si se bloquea, sale la ventana de copiar.)*
3. **Reclamar**: el miembro pelea con el enemigo en su objetivo hasta matarlo → «Reclamar recompensa». *(Comprueba que `UnitIsDead("target")` da verdadero con el cadáver de un jugador en Forever y que el aviso sale en 1 segundo; prueba también «Ahora no» y reclamar desde la pestaña.)*
4. **Aprobar**: el oficial acepta → DKP apuntado una vez en Hermandad > Botín (acepta otra vez: nada nuevo); con oro, «oro pendiente» → «Marcar pagado». El miembro recibe el aviso y su cabeza sale en el muro.
5. **Discord se actualiza**: anunciar la cabeza cobrada (`ev=claim … cl=…`) y retirar otra recompensa con «Retirar y avisar en Discord» (`ev=end`).
