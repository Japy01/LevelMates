# Lista de guerra — Fase 1 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La fase 1 de la lista de guerra del addon Forever Guild: lista personal, asesinos de la hermandad (`wk`) y hermandades en guerra (`wg`); detección por placa de nombre, objetivo y ratón con calavera/espadas, aviso en pantalla, sonido y línea en el chat (una vez cada 5 minutos por enemigo); avistamientos `ws` compartidos con la hermandad (deduplicados, con enlace de ruta); y, tras morir a manos de un jugador fuera de campos de batalla y arenas, la pregunta de dónde apuntar al asesino, leída del resumen de muerte (la única excepción escrita a «nada de combate»). Todo visible en Hermandad → Guerra y con `/lm guerra`.

**Architecture:** Cuatro archivos nuevos, en este orden en el `.toc` (tras `GuildAnnouncements.lua`): `War.lua` (las tres listas sobre el sistema de registros de `Sync.lua`, permisos, consultas y nombres de otros jugadores), `WarWatch.lua` (detección, marcas, avisos y avistamientos), `WarDeath.lua` (el único que lee `C_DeathRecap`; lanza `LM_WAR_KILLED_BY`) y `WarView.lua` (la subpestaña, sus botones, menús y diálogos, el diálogo de muerte y los comandos). `Board.lua` solo se engancha en los mismos puntos que `announcements` y delega en `WarView`. Opciones en `Settings.lua`/`Core.lua`, textos en los dos idiomas, la regla nueva en `tests/policy.test.mjs`, README y CHANGELOG. Las formas de datos son las del spec, para que la fase 2 (recompensas `wb`/`wc`/`wa`, carteles, Discord, muro `bty`/`bhd`) se añada sin migrar nada.

**Tech Stack:** Lua 5.1 (cliente WoW Forever 1.60.1, API de motor Retail); pruebas con node + fengari (`npm test`; una prueba: `node tools/run-lua-test.mjs LevelMates tests/X.test.lua`; varios clientes: `node tests/X.net.mjs` con `tools/lua-net.mjs`); stub del cliente en `tools/wow-stub.lua`.

**Spec:** `docs/superpowers/specs/2026-12-01-levelmates-war-list-design.md` (aprobado). Este plan cubre solo la fase 1.

---

## Antes de empezar

- **Rama:** `feat/lista-guerra` (ya creada). Otra persona desarrolla el addon a la vez: no toques otras ramas y **no hagas push**. Commits pequeños, uno por tarea, con mensajes en el estilo del repo (`feat(war): …`, `test(war): …`, `docs(war): …`), sin líneas `Co-Authored-By` ni firmas de IA.
- **Cómo se prueban las cosas aquí:** `tools/run-lua-test.mjs` carga el stub, después **cada archivo listado en `LevelMates/LevelMates.toc` en su orden**, y por último la prueba; un archivo que no esté en el `.toc` no existe para las pruebas. Las pruebas son Lua con `assert`. Ayudas del stub: `STUB.Fire(evento, …)` (dispara un evento a los marcos que lo escuchan), `STUB.Advance(segundos)` (avanza el reloj y ejecuta temporizadores), `STUB.Receive(prefijo, texto, canal, remitente)` (entrega un mensaje de addon), `STUB.sent` (lo enviado; `ns.Comm.Decode(msg)` lo lee), `STUB.printed` (lo escrito en el chat), `UIErrorsFrame.messages` (el centro de la pantalla), `STUB.sounds`, `STUB.units[token] = { name, surname, player, guild, classFile }`, `STUB.guildMembers`, `STUB.guildRoles = { Nombre = 2 }` (2 = oficial, 1 = maestro; llama después a `ns.Roster.InvalidateGuildRoster()`), `STUB.iAmOfficer`/`STUB.iAmLeader` (yo), `STUB.Rec{…}` (rellena `id`, `v`, `e` de un registro), `STUB.lastPopup`/`STUB.lastDialog` (último `StaticPopup_Show`), `STUB.lastMenu`/`STUB.MenuEntry(texto)` (último menú contextual). El jugador del stub se llama `Tester` (reino `Testrealm`, hermandad `Test Guild`, zona `Mulgore`, mapa 1412); sus compañeros por defecto: `Mario`, `Ana`, `Luis`.
- **La suite completa** (`npm test`) tarda unos 15 minutos (≈260 archivos). Ejecuta la prueba de cada tarea y su lista de pruebas vecinas; la suite completa, en las tareas que tocan piezas compartidas (stub, `Board.lua`) y al final.
- **fengari es Lua 5.3; el juego, Lua 5.1.** El código no usa nada de 5.2+ (ni `goto`, ni `//`, ni operadores de bits); los números que se formatean con `%d` son enteros (`math.floor`).
- **Valores secretos de Forever:** toda lectura de la API del juego pasa por `ns.Plain` (un secreto es `nil`), toda comparación de nombres por `ns.Same`, y toda llamada nueva del juego va con `pcall`.
- **Chat solo con clic:** nada de este plan escribe en un chat público ni de hermandad (`SendChatMessage`); las líneas «en el chat» son `print` locales (`ns.Chat`/`ns.Say`). Los anuncios en el chat de la hermandad son de la fase 2.
- **Comprobado:** el código de este plan se ejecutó tarea a tarea sobre una copia del repositorio: cada prueba falla con el mensaje indicado antes de implementar y pasa después, y la suite completa pasa al final.

## Estructura de archivos

| Archivo | Crear / modificar | Responsabilidad |
|---|---|---|
| `tools/wow-stub.lua` | Modificar | Apellido, hermandad y clase de otras unidades; `C_NamePlate`; `C_DeathRecap` falso (`STUB.recaps`); tipo de instancia (`STUB.instanceType`). |
| `LevelMates/Locales/enUS.lua`, `esES.lua` | Modificar | Textos de la lista de guerra (mismo bloque, mismas claves, mismo orden) y la entrada de `/lm guerra` en `CMD_LIST`. |
| `LevelMates/Core.lua` | Modificar | `DEFAULTS` de los seis interruptores; `ns.JoinName(name, second)` (lo que `ns.Me()` ya hacía, para cualquier unidad). |
| `LevelMates/War.lua` | Crear | Las tres listas: registros `wk`/`wg` (`Sync.lua`), lista personal, permisos, índice y consultas (`War.Find`, `War.Killers`, `War.Guilds`, `War.Personal`), alta/baja, «visto por última vez», nombres/hermandad/clase de otro jugador. |
| `LevelMates/WarWatch.lua` | Crear | Detección (placas, objetivo, ratón), calavera/espadas, avisos con anti-spam de 5 min, avistamientos `ws` (enviar, recibir, deduplicar, enlace de ruta). |
| `LevelMates/WarDeath.lua` | Crear | Única pieza que lee `C_DeathRecap`: tras `PLAYER_DEAD`, fuera de campos de batalla/arenas, saca al asesino; suma la muerte si ya está en la lista de la hermandad o lanza `LM_WAR_KILLED_BY`. |
| `LevelMates/WarView.lua` | Crear | Subpestaña Hermandad → Guerra (vistas Asesinos / Hermandades, filtro «Mi lista», filas, tooltip, menús, «Apuntar asesino», «Declarar guerra»), diálogo de muerte y `/lm guerra`. |
| `LevelMates/Board.lua` | Modificar | Registra la subpestaña `war` en los puntos de enganche de `announcements`; exporta `ClearRow`, `RowBg`, `SetClassIcon`, `ClassColor`. |
| `LevelMates/Settings.lua` | Modificar | Cabecera «Lista de guerra» en Opciones → Avisos con seis interruptores; `warSightScreen` en `S.QUIET_KEYS`. |
| `LevelMates/LevelMates.toc` | Modificar | Los cuatro archivos nuevos tras `GuildAnnouncements.lua`; notas del addon. |
| `tests/policy.test.mjs` | Modificar | `C_DeathRecap` solo en `WarDeath.lua`. |
| `README.md`, `CHANGELOG.md` | Modificar | La lista de guerra en inglés y español, Privacidad con la excepción escrita, política, comandos; entrada «Unreleased». |
| `tests/war_*.test.lua`, `tests/war_sync.net.mjs` | Crear | Pruebas de cada tarea (stub, textos, núcleo, nombres, listas, avisos, avistamientos, muerte, pestaña, acciones, diálogo, comandos, opciones, varios clientes). |

## Huecos del spec y cómo se resuelven aquí

1. **Mismo jugador con o sin apellido.** El resumen de muerte puede dar «Nombre» y la placa «Nombre Apellido». `War.Find` los trata como el mismo si a uno le falta el apellido (nunca si los dos tienen apellidos distintos) y sin distinguir mayúsculas; al apuntar se reutiliza la grafía guardada para que los ids coincidan.
2. **El asesino del resumen.** «El primer jugador en los 20 s anteriores a la muerte» se implementa como «el jugador del evento más cercano a la muerte, como mucho 20 s antes del evento más reciente», que no depende del orden de la lista ni del reloj del cliente.
3. **Id repetido del resumen.** Se recuerda solo en memoria (los ids del resumen son de la sesión; guardarlo entre sesiones podría tapar una muerte real).
4. **Anti-spam de avisos.** «Una vez cada 5 minutos, y otra vez si desaparece 5 minutos» = avisa cuando lleva 5 minutos sin verlo; cada detección renueva la hora.
5. **`ws` lleva además `g` (opcional):** la hermandad del enemigo, para que quien recibe reconozca a un miembro de una hermandad en guerra que no está apuntado. Quien recibe solo muestra avistamientos de compañeros y de enemigos que sus propias listas de la hermandad conocen.
6. **Sin posición compartida**, el avistamiento lleva solo la zona (sin enlace de ruta), como manda la opción «Compartir mi posición».
7. **Espadas cruzadas:** el icono del juego `Interface\Icons\Ability_DualWield`; un asesino apuntado que además es de una hermandad en guerra lleva calavera (es más grave).
8. **Interruptores:** `warSkull`, `warScreen`, `warSound`, `warChat`, `warSightScreen` (apagado), `warAsk`. El sonido respeta también el interruptor general «Sonido»; el modo tranquilo apaga solo `warSightScreen`. «Preguntar al morir» apagado quita la pregunta pero no la suma automática de un asesino ya apuntado ni el recuerdo del último asesino.
9. **`w` (última víctima)** es siempre quien escribe el registro (un registro por víctima); **`z`** es la zona donde me mató (o donde estaba al apuntarlo a mano). «Visto por última vez» (zona y hora) se guarda en local a partir de mis detecciones y de los avistamientos recibidos.
10. **Notas del `.toc`:** «Nothing from combat» pasa a «Nothing from combat, save who killed you» (y en español), para no decir algo falso en la lista de addons.
11. **Puesta al día:** `wk` y `wg` pasan a quien entra más tarde hasta 300 y 50 registros (`relayMax`); por defecto `Sync.lua` solo pasa 20.

### Tarea 1: El entorno de pruebas conoce lo que lee la lista de guerra

**Files:**
- Modify: `tools/wow-stub.lua` (líneas 155, 159, 164, 380 y ~453 del original; y al final del archivo)
- Create: `tests/war_stub.test.lua`

El stub (`tools/wow-stub.lua`) imita la API del cliente. Hoy `UnitName(unit)` de `STUB.units` no da apellido, `GetGuildInfo` y `UnitClass` contestan siempre lo del jugador, `IsInInstance` solo distingue "party"/"none" y no existen `C_NamePlate` ni `C_DeathRecap`. Se amplía sin cambiar lo que ya contestaba (las pruebas existentes no cambian).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_stub.test.lua`:

```lua
-- The stub knows what the war list reads: other players' surnames, guilds and classes, nameplates, the death recap
-- and the kind of instance (spec 2026-12-01-levelmates-war-list-design)
STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos", classFile = "ROGUE" }
local name, second = UnitName("target")
assert(name == "Malo" and second == "Feo", "a surname as the second value")
assert(GetGuildInfo("target") == "Los Rojos" and GetGuildInfo("player") == STUB.player.guild, "a unit's own guild")
assert(select(2, UnitClass("target")) == "ROGUE" and select(2, UnitClass("player")) == "WARRIOR", "a unit's class")
STUB.units.mouseover = { name = "Sin", player = true }
assert(GetGuildInfo("mouseover") == nil and select(2, UnitName("mouseover")) == nil, "no guild, no surname")
-- nameplates: one frame per token, kept while the unit is there
STUB.units.nameplate1 = { name = "Malo", player = true }
local plate = C_NamePlate.GetNamePlateForUnit("nameplate1")
assert(plate and plate == C_NamePlate.GetNamePlateForUnit("nameplate1") and plate.namePlateUnitToken == "nameplate1", "a plate per token")
assert(C_NamePlate.GetNamePlateForUnit("nameplate9") == nil, "no unit, no plate")
local listed = 0
for _, p in ipairs(C_NamePlate.GetNamePlates()) do if p == plate then listed = listed + 1 end end
assert(listed == 1, "listed")
-- the death recap
assert(#C_DeathRecap.GetRecapIDs() == 0, "none yet")
STUB.recaps[1] = { id = 7, events = { { sourceName = "Malo", sourceGUID = "Player-1-A", timestamp = 10 } } }
assert(C_DeathRecap.GetRecapIDs()[1] == 7 and C_DeathRecap.GetRecapEvents(7)[1].sourceName == "Malo" and C_DeathRecap.GetRecapEvents(8) == nil, "recaps by id")
-- the kind of instance
assert(select(2, IsInInstance()) == "none")
STUB.inInstance, STUB.instanceType = true, "pvp"
assert(IsInInstance() == true and select(2, IsInInstance()) == "pvp" and select(2, GetInstanceInfo()) == "pvp", "a battleground")
STUB.instanceType = nil
assert(select(2, IsInInstance()) == "party", "a dungeon, as before")
STUB.inInstance = nil
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_stub.test.lua
```

Falla con:

```
LUA ERROR in tests/war_stub.test.lua: tests/war_stub.test.lua:5: a surname as the second value
```

- [ ] **Paso 3: Implementa**


En `tools/wow-stub.lua` (línea 155), busca:

```lua
function UnitClass(u) return "Warrior", "WARRIOR", 1 end
```

y sustitúyelo por:

```lua
-- another unit's class: STUB.units[u].classFile when a test gives one
function UnitClass(u)
	local x = STUB.units and STUB.units[u]
	if x and x.classFile then return x.classFile, x.classFile, 0 end
	return "Warrior", "WARRIOR", 1
end
```

En `tools/wow-stub.lua` (línea 159), busca:

```lua
function GetGuildInfo(u) return STUB.player.guild, "Member", 3, STUB.player.realm end
```

y sustitúyelo por:

```lua
-- another unit's guild: STUB.units[u].guild (nil: in no guild)
function GetGuildInfo(u)
	if u ~= "player" and STUB.units and STUB.units[u] then return STUB.units[u].guild end
	return STUB.player.guild, "Member", 3, STUB.player.realm
end
```

En `tools/wow-stub.lua` (línea 164), busca:

```lua
function IsInInstance() return STUB.inInstance == true, STUB.inInstance and "party" or "none" end
```

y sustitúyelo por:

```lua
function IsInInstance() return STUB.inInstance == true, STUB.instanceType or (STUB.inInstance and "party" or "none") end   -- STUB.instanceType: "pvp", "arena"…
```

En `tools/wow-stub.lua` (línea 380), busca:

```lua
function GetInstanceInfo() return STUB.instanceName or "Mulgore", STUB.inInstance and "party" or "none", 0, "", 5, 0, false, STUB.instanceId or 0 end
```

y sustitúyelo por:

```lua
function GetInstanceInfo() return STUB.instanceName or "Mulgore", STUB.instanceType or (STUB.inInstance and "party" or "none"), 0, "", 5, 0, false, STUB.instanceId or 0 end
```

En `tools/wow-stub.lua` (línea ~453, sección «Units (rares)»), busca:

```lua
function UnitName(u) if STUB.units[u] then return STUB.units[u].name end; return realUnitName(u) end
```

y sustitúyelo por:

```lua
function UnitName(u) if STUB.units[u] then return STUB.units[u].name, STUB.units[u].surname end; return realUnitName(u) end   -- Forever: the surname where the realm would go
```

Añade al final de `tools/wow-stub.lua`:

```lua
-- War list: nameplates (one frame per token while its unit is in STUB.units, kept as the client recycles them) and
-- the death recap (STUB.recaps = { { id = n, events = { { sourceName, sourceGUID, timestamp } } } }).
STUB.plates = {}
C_NamePlate = {
	GetNamePlateForUnit = function(unit)
		if not STUB.units[unit] then return nil end
		local plate = STUB.plates[unit]
		if not plate then plate = CreateFrame("Frame"); plate.namePlateUnitToken = unit; STUB.plates[unit] = plate end
		return plate
	end,
	GetNamePlates = function()
		local out = {}
		for unit, plate in pairs(STUB.plates) do if STUB.units[unit] then out[#out + 1] = plate end end
		return out
	end,
}
STUB.recaps = {}
C_DeathRecap = {
	GetRecapIDs = function() local out = {}; for i, r in ipairs(STUB.recaps) do out[i] = r.id end; return out end,
	GetRecapEvents = function(id) for _, r in ipairs(STUB.recaps) do if r.id == id then return r.events end end; return nil end,
	HasRecapEvents = function(id) for _, r in ipairs(STUB.recaps) do if r.id == id then return #r.events > 0 end end; return false end,
}
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_stub.test.lua
```

Salida: `ok tests/war_stub.test.lua`.

- [ ] **Paso 5: La suite completa sigue pasando**

```bash
npm test
```

Todo `ok …` y, al final, `ok policy`; código de salida 0 (unos 15 minutos).

- [ ] **Paso 6: Commit**

```bash
git add tools/wow-stub.lua tests/war_stub.test.lua
git commit -m "feat(war): the test stub knows surnames, guilds and classes of other units, nameplates, the death recap and the instance kind"
```

### Tarea 2: Los textos de la lista de guerra, en inglés y en español

**Files:**
- Modify: `LevelMates/Locales/enUS.lua` (al final, y `L.CMD_LIST` en la línea 443)
- Modify: `LevelMates/Locales/esES.lua` (al final, y `L.CMD_LIST` en la línea 444)
- Create: `tests/war_locale.test.lua`

Todas las claves nuevas van en un bloque al final de cada archivo, en el mismo orden en los dos (la norma del proyecto: mismas claves, misma posición). `ns.L` en inglés tiene un `__index` que devuelve la clave si falta, por eso la prueba usa `rawget`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_locale.test.lua`:

```lua
-- Every war list string in English and in Spanish, with the same %s/%d, and /lm guerra in the command list
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local KEYS = { "TAB_WAR", "HEAD_WAR", "SUB_WAR", "SEARCH_WAR", "WAR_COL_KILLS", "WAR_COL_DETAILS", "WAR_COL_SEEN_WHERE", "WAR_COL_SEEN",
	"WAR_COL_GUILD", "WAR_COL_BY", "WAR_COL_SINCE", "WAR_VIEW_KILLERS", "WAR_VIEW_GUILDS", "WAR_MY_LIST", "WAR_GUILD_LIST", "WAR_ADD", "WAR_DECLARE",
	"WAR_KILLERS_EMPTY", "WAR_MINE_EMPTY", "WAR_GUILDS_EMPTY", "WAR_BY", "WAR_TT_VICTIM", "WAR_MENU_TO_MINE", "WAR_MENU_TO_GUILD", "WAR_MENU_REMOVE",
	"WAR_MENU_REMOVE_MINE", "WAR_MENU_RETIRE", "WAR_ADD_PROMPT", "WAR_DECLARE_PROMPT", "WAR_TO_MINE", "WAR_TO_GUILD", "WAR_NO", "WAR_DEATH_ASK",
	"WAR_DEATH_AGAIN", "WAR_ADDED_MINE", "WAR_ADDED_GUILD", "WAR_REMOVED", "WAR_REMOVED_MINE", "WAR_DECLARED", "WAR_RETIRED", "WAR_NOT_FOUND",
	"WAR_BAD_NAME", "WAR_IS_MATE", "WAR_NOT_OFFICER", "WAR_OWN_GUILD", "WAR_CMD_USAGE", "WAR_ALERT_KILLER", "WAR_ALERT_GUILD", "WAR_ALERT_MINE",
	"WAR_SIGHTED", "WAR_WHO_KILLER", "WAR_WHO_GUILD", "OPT_NOTICE_WAR", "OPT_WAR_SKULL", "OPT_WAR_SKULL_TT", "OPT_WAR_SCREEN", "OPT_WAR_SCREEN_TT",
	"OPT_WAR_SOUND", "OPT_WAR_SOUND_TT", "OPT_WAR_CHAT", "OPT_WAR_CHAT_TT", "OPT_WAR_SIGHT_SCREEN", "OPT_WAR_SIGHT_SCREEN_TT", "OPT_WAR_ASK", "OPT_WAR_ASK_TT" }
local function marks(s) local out = {}; for m in tostring(s):gmatch("%%[sd]") do out[#out + 1] = m end; return table.concat(out) end
for _, k in ipairs(KEYS) do
	local en, es = rawget(ns.L, k), ns.LocaleES[k]
	assert(type(en) == "string" and en ~= "", "English lacks " .. k)
	assert(type(es) == "string" and es ~= "", "Spanish lacks " .. k)
	assert(marks(en) == marks(es), "the same %s/%d in both: " .. k)
end
local function listed(list, cmd) for _, c in ipairs(list) do if c[1] == cmd then return true end end; return false end
assert(listed(ns.L.CMD_LIST, "war") and listed(ns.LocaleES.CMD_LIST, "guerra"), "the command in /lm help")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_locale.test.lua
```

Falla con:

```
LUA ERROR in tests/war_locale.test.lua: tests/war_locale.test.lua:15: English lacks TAB_WAR
```

- [ ] **Paso 3: Implementa**


Añade al final de `LevelMates/Locales/enUS.lua`:

```lua
-- War list (spec 2026-12-01-levelmates-war-list-design, phase 1)
L.TAB_WAR = "War"; L.HEAD_WAR = "War list"; L.SUB_WAR = "Who kills the guild, and the guilds we are at war with."; L.SEARCH_WAR = "Name, guild or note..."
L.WAR_COL_KILLS = "Kills"; L.WAR_COL_DETAILS = "Guild · victims · note"; L.WAR_COL_SEEN_WHERE = "Last seen in"; L.WAR_COL_SEEN = "Seen"
L.WAR_COL_GUILD = "Guild"; L.WAR_COL_BY = "Declared by"; L.WAR_COL_SINCE = "Since"
L.WAR_VIEW_KILLERS = "Killers"; L.WAR_VIEW_GUILDS = "Guilds at war"; L.WAR_MY_LIST = "My list"; L.WAR_GUILD_LIST = "Guild's list"
L.WAR_ADD = "Add killer"; L.WAR_DECLARE = "Declare war"
L.WAR_KILLERS_EMPTY = "Nobody on the guild's list. When a player kills you, you are asked where to add them."
L.WAR_MINE_EMPTY = "Your own list is empty. Only you see it."
L.WAR_GUILDS_EMPTY = "No guild at war. The guild master and officers declare wars."
L.WAR_BY = "killed %s"; L.WAR_TT_VICTIM = "%s: %d"
L.WAR_MENU_TO_MINE = "Add to my list"; L.WAR_MENU_TO_GUILD = "Add to the guild's list"; L.WAR_MENU_REMOVE = "Remove"; L.WAR_MENU_REMOVE_MINE = "Remove from my list"; L.WAR_MENU_RETIRE = "End the war"
L.WAR_ADD_PROMPT = "The player's name, and a note after a comma (optional)."
L.WAR_DECLARE_PROMPT = "The guild to declare war on, and a note after a comma (optional)."
L.WAR_TO_MINE = "My list"; L.WAR_TO_GUILD = "Guild's list"; L.WAR_NO = "No"
L.WAR_DEATH_ASK = "%s killed you. Where do you add them?\n(A note below, optional.)"
L.WAR_DEATH_AGAIN = "%s killed you again: %d deaths to the guild."
L.WAR_ADDED_MINE = "%s is on your list."; L.WAR_ADDED_GUILD = "%s is on the guild's list."; L.WAR_REMOVED = "%s removed (%d)."; L.WAR_REMOVED_MINE = "%s is off your list."
L.WAR_DECLARED = "War declared on %s."; L.WAR_RETIRED = "The war with %s is over."; L.WAR_NOT_FOUND = "%s is not on the lists."
L.WAR_BAD_NAME = "Write a player's name, or target them."; L.WAR_IS_MATE = "%s is in your guild, not an enemy."
L.WAR_NOT_OFFICER = "Only the guild master and officers declare or end wars."; L.WAR_OWN_GUILD = "That is your own guild."
L.WAR_CMD_USAGE = "/lm war  ·  /lm war add [guild] [name][, note]  ·  /lm war remove <name>"
L.WAR_ALERT_KILLER = "%s is here: killed the guild %d times (%s)"; L.WAR_ALERT_GUILD = "%s is here, from %s (at war)"; L.WAR_ALERT_MINE = "%s is here: on your list (%d deaths)"
L.WAR_SIGHTED = "%s (%s) seen in %s by %s"; L.WAR_WHO_KILLER = "killer of %s"; L.WAR_WHO_GUILD = "%s, at war"
L.OPT_NOTICE_WAR = "War list"
L.OPT_WAR_SKULL = "Skull over their nameplate"; L.OPT_WAR_SKULL_TT = "A skull over a listed killer's nameplate (crossed swords for a guild at war)."
L.OPT_WAR_SCREEN = "War notice on screen"; L.OPT_WAR_SCREEN_TT = "When someone from the war list is near, say it in the middle of the screen."
L.OPT_WAR_SOUND = "War notice sound"; L.OPT_WAR_SOUND_TT = "The raid warning sound when someone from the war list is near (with Sound on)."
L.OPT_WAR_CHAT = "War notice in chat"; L.OPT_WAR_CHAT_TT = "A chat line with the note when someone from the war list is near, and the guild's sightings."
L.OPT_WAR_SIGHT_SCREEN = "Guild sightings on screen"; L.OPT_WAR_SIGHT_SCREEN_TT = "Also show in the middle of the screen where guildmates saw someone from the war list."
L.OPT_WAR_ASK = "Ask about my killer"; L.OPT_WAR_ASK_TT = "When a player kills you outside battlegrounds and arenas, ask where to add them."
```

Añade al final de `LevelMates/Locales/esES.lua`:

```lua
-- Lista de guerra (spec 2026-12-01-levelmates-war-list-design, fase 1)
L.TAB_WAR = "Guerra"; L.HEAD_WAR = "Lista de guerra"; L.SUB_WAR = "Quién mata a la hermandad, y las hermandades con las que estamos en guerra."; L.SEARCH_WAR = "Nombre, hermandad o nota..."
L.WAR_COL_KILLS = "Muertes"; L.WAR_COL_DETAILS = "Hermandad · víctimas · nota"; L.WAR_COL_SEEN_WHERE = "Visto en"; L.WAR_COL_SEEN = "Visto"
L.WAR_COL_GUILD = "Hermandad"; L.WAR_COL_BY = "Declarada por"; L.WAR_COL_SINCE = "Desde"
L.WAR_VIEW_KILLERS = "Asesinos"; L.WAR_VIEW_GUILDS = "Hermandades en guerra"; L.WAR_MY_LIST = "Mi lista"; L.WAR_GUILD_LIST = "La de la hermandad"
L.WAR_ADD = "Apuntar asesino"; L.WAR_DECLARE = "Declarar guerra"
L.WAR_KILLERS_EMPTY = "Nadie en la lista de la hermandad. Cuando un jugador te mate, te preguntará dónde apuntarlo."
L.WAR_MINE_EMPTY = "Tu lista está vacía. Solo la ves tú."
L.WAR_GUILDS_EMPTY = "Ninguna hermandad en guerra. Las declaran el maestro y los oficiales."
L.WAR_BY = "mató a %s"; L.WAR_TT_VICTIM = "%s: %d"
L.WAR_MENU_TO_MINE = "Apuntar en mi lista"; L.WAR_MENU_TO_GUILD = "Apuntar en la de la hermandad"; L.WAR_MENU_REMOVE = "Quitar"; L.WAR_MENU_REMOVE_MINE = "Quitar de mi lista"; L.WAR_MENU_RETIRE = "Terminar la guerra"
L.WAR_ADD_PROMPT = "El nombre del jugador y, tras una coma, una nota (opcional)."
L.WAR_DECLARE_PROMPT = "La hermandad a la que declaras la guerra y, tras una coma, una nota (opcional)."
L.WAR_TO_MINE = "En mi lista"; L.WAR_TO_GUILD = "En la de la hermandad"; L.WAR_NO = "No"
L.WAR_DEATH_ASK = "Te ha matado %s. ¿Dónde lo apuntas?\n(Debajo, una nota opcional.)"
L.WAR_DEATH_AGAIN = "%s te ha vuelto a matar: %d muertes a la hermandad."
L.WAR_ADDED_MINE = "%s está en tu lista."; L.WAR_ADDED_GUILD = "%s está en la lista de la hermandad."; L.WAR_REMOVED = "%s quitado (%d)."; L.WAR_REMOVED_MINE = "%s ya no está en tu lista."
L.WAR_DECLARED = "Guerra declarada a %s."; L.WAR_RETIRED = "Se acabó la guerra con %s."; L.WAR_NOT_FOUND = "%s no está en las listas."
L.WAR_BAD_NAME = "Escribe el nombre de un jugador, o ponlo en tu objetivo."; L.WAR_IS_MATE = "%s es de tu hermandad, no un enemigo."
L.WAR_NOT_OFFICER = "Solo el maestro y los oficiales declaran o terminan guerras."; L.WAR_OWN_GUILD = "Es tu propia hermandad."
L.WAR_CMD_USAGE = "/lm guerra  ·  /lm guerra apuntar [hermandad] [nombre][, nota]  ·  /lm guerra quitar <nombre>"
L.WAR_ALERT_KILLER = "%s está aquí: ha matado %d veces a la hermandad (%s)"; L.WAR_ALERT_GUILD = "%s está aquí, de %s (en guerra)"; L.WAR_ALERT_MINE = "%s está aquí: en tu lista (%d muertes)"
L.WAR_SIGHTED = "%s (%s) visto en %s por %s"; L.WAR_WHO_KILLER = "asesino de %s"; L.WAR_WHO_GUILD = "%s, en guerra"
L.OPT_NOTICE_WAR = "Lista de guerra"
L.OPT_WAR_SKULL = "Calavera sobre su placa"; L.OPT_WAR_SKULL_TT = "Una calavera sobre la placa de nombre de un asesino apuntado (espadas cruzadas si es de una hermandad en guerra)."
L.OPT_WAR_SCREEN = "Aviso de guerra en pantalla"; L.OPT_WAR_SCREEN_TT = "Cuando alguien de la lista de guerra está cerca, lo dice en el centro de la pantalla."
L.OPT_WAR_SOUND = "Sonido del aviso de guerra"; L.OPT_WAR_SOUND_TT = "El sonido de aviso de banda cuando alguien de la lista de guerra está cerca (con el sonido activado)."
L.OPT_WAR_CHAT = "Aviso de guerra en el chat"; L.OPT_WAR_CHAT_TT = "Una línea en el chat con la nota cuando alguien de la lista de guerra está cerca, y los avistamientos de la hermandad."
L.OPT_WAR_SIGHT_SCREEN = "Avistamientos de la hermandad en pantalla"; L.OPT_WAR_SIGHT_SCREEN_TT = "Muestra también en el centro de la pantalla dónde han visto tus hermanos a alguien de la lista de guerra."
L.OPT_WAR_ASK = "Preguntar por mi asesino"; L.OPT_WAR_ASK_TT = "Cuando un jugador te mata fuera de campos de batalla y arenas, pregunta dónde apuntarlo."
```

En `LevelMates/Locales/enUS.lua` (dentro de `L.CMD_LIST`, línea 443), busca:

```lua
{ "wall", "the guild wall" }
```

y sustitúyelo por:

```lua
{ "wall", "the guild wall" }, { "war", "the war list: killers and guilds at war" }
```

En `LevelMates/Locales/esES.lua` (dentro de `L.CMD_LIST`, línea 444), busca:

```lua
{ "muro", "el muro de la hermandad" }
```

y sustitúyelo por:

```lua
{ "muro", "el muro de la hermandad" }, { "guerra", "la lista de guerra: asesinos y hermandades en guerra" }
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_locale.test.lua
```

Salida: `ok tests/war_locale.test.lua`.

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/Locales/enUS.lua LevelMates/Locales/esES.lua tests/war_locale.test.lua
git commit -m "feat(war): war list strings in English and Spanish"
```

### Tarea 3: Valores por defecto de los avisos y `ns.JoinName` (Nombre Apellido de cualquier unidad)

**Files:**
- Modify: `LevelMates/Core.lua:6-11` (DEFAULTS) y `LevelMates/Core.lua:105-117` (`ns.Me`)
- Create: `tests/war_core.test.lua`

Los seis interruptores del spec (calavera, pantalla, sonido, chat, avistamientos ajenos en pantalla, preguntar al morir) van en `DEFAULTS`, todos encendidos salvo los avistamientos ajenos en pantalla. La lógica de `ns.Me()` que junta «Nombre Apellido» se saca a `ns.JoinName(name, second)` para usarla con otras unidades (DRY); `ns.Me()` sigue llamando a `UnitName("player")` en cada llamada (lo exige `tests/surname.test.lua`).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_core.test.lua`:

```lua
-- The war list's switches have their defaults (all on but guildmates' sightings on screen), and another player's
-- "Name Surname" is put together as mine is
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
local want = { warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true }
for k, v in pairs(want) do assert(ns.DEFAULTS[k] == v and ns.db.settings[k] == v, k .. " defaults to " .. tostring(v)) end
assert(ns.JoinName("Malo", "Feo") == "Malo Feo", "a surname")
assert(ns.JoinName("Malo", nil) == "Malo" and ns.JoinName("Malo", "") == "Malo", "no surname")
assert(ns.JoinName("Malo", GetRealmName()) == "Malo", "a realm is no surname")
assert(ns.Me() == "Tester", "me, as before")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_core.test.lua
```

Falla con:

```
LUA ERROR in tests/war_core.test.lua: tests/war_core.test.lua:6: warSkull defaults to true
```

- [ ] **Paso 3: Implementa**


En `LevelMates/Core.lua` (final de `DEFAULTS`, líneas 10-11), busca:

```lua
	wishRollAlerts = true, wishLootAlerts = true,
}
```

y sustitúyelo por:

```lua
	wishRollAlerts = true, wishLootAlerts = true,
	warSkull = true, warScreen = true, warSound = true, warChat = true, warSightScreen = false, warAsk = true,   -- the war list's notices (spec 2026-12-01)
}
```

En `LevelMates/Core.lua` (líneas 105-117), busca:

```lua
-- My name as the guild sees it. On Forever a character can be "Name Surname", and UnitName("player") then gives the
-- surname where the realm would go: put them back together (a realm there, from other clients, is no surname).
function ns.Me()
	local name, second = UnitName("player")
	if second and second ~= "" then
		local function norm(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end
		local realm = norm(GetRealmName())
		if norm(second) ~= realm and not (GetNormalizedRealmName and norm(second) == norm(GetNormalizedRealmName())) then
			return name .. " " .. second
		end
	end
	return name
end
```

y sustitúyelo por:

```lua
-- A name as the guild sees it. On Forever a character can be "Name Surname", and UnitName(unit) then gives the
-- surname where the realm would go: put them back together (a realm there, from other clients, is no surname).
function ns.JoinName(name, second)
	if second and second ~= "" then
		local function norm(s) return (tostring(s or ""):lower():gsub("[^%w]", "")) end
		local realm = norm(GetRealmName())
		if norm(second) ~= realm and not (GetNormalizedRealmName and norm(second) == norm(GetNormalizedRealmName())) then
			return name .. " " .. second
		end
	end
	return name
end
function ns.Me() return ns.JoinName(UnitName("player")) end
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_core.test.lua
```

Salida: `ok tests/war_core.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/surname.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/Core.lua tests/war_core.test.lua
git commit -m "feat(war): notice defaults and ns.JoinName for anyone's Name Surname"
```

### Tarea 4: `War.lua` (1/2): nombres, hermandad y clase de otro jugador, a prueba de secretos

**Files:**
- Create: `LevelMates/War.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `GuildAnnouncements.lua`)
- Create: `tests/war_names.test.lua`

El ejecutor de pruebas carga los archivos que lista el `.toc`, en su orden: un archivo nuevo que no esté en el `.toc` no existe para las pruebas. `War.lua` va tras `GuildAnnouncements.lua` (necesita `ns.Sync`, `ns.Comm`, `ns.Roster`, ya cargados) y antes de `Sim.lua`.

**Interfaz.** Produce: `War.Clean(text, max)`, `War.CleanName(name)`, `War.ClassWord(c)`, `War.UnitIsPlayer(unit)`, `War.UnitName(unit)` («Nombre Apellido» con `ns.JoinName`), `War.UnitGuild(unit)`, `War.UnitClass(unit)`, `War.Zone()`; constantes `War.NAME = 48`, `War.NOTE = 100`, `War.ZONE = 40`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_names.test.lua`:

```lua
-- What the game says of another player, made safe for the war list: "Name Surname", guild and class; secrets and
-- failing calls are nil, never an error
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(1)
local War = ns.War
-- text for records
assert(War.Clean("a|b\nc", 100) == "a b c" and War.Clean("   ", 10) == nil and War.Clean(nil, 10) == nil, "one plain line")
assert(#War.Clean(string.rep("é", 80), 100) <= 100, "cut on a whole character")
assert(War.CleanName("Malo-" .. GetRealmName()) == "Malo" and War.CleanName("Malo Feo") == "Malo Feo", "my realm is cut")
assert(War.ClassWord("ROGUE") == "ROGUE" and War.ClassWord("rogue") == nil and War.ClassWord("RO|GUE") == nil, "a class file")
assert(War.Zone() == "Mulgore", "where I am")
-- another player
STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos", classFile = "ROGUE" }
assert(War.UnitIsPlayer("target") and War.UnitName("target") == "Malo Feo", "Name Surname: " .. tostring(War.UnitName("target")))
assert(War.UnitGuild("target") == "Los Rojos" and War.UnitClass("target") == "ROGUE", "guild and class")
STUB.units.target = { name = "Solo", surname = GetRealmName(), player = true }
assert(War.UnitName("target") == "Solo" and War.UnitGuild("target") == nil, "a realm is no surname; no guild")
STUB.units.target = { name = "Lobo" }
assert(not War.UnitIsPlayer("target"), "not a player")
-- secrets and failing calls
issecretvalue = function(v) return v == "Secreto" end
STUB.units.target = { name = "Secreto", player = true, guild = "Secreto" }
assert(War.UnitName("target") == nil and War.UnitGuild("target") == nil, "secrets are nil")
issecretvalue = nil
local realGuild = GetGuildInfo
GetGuildInfo = function() error("protected") end
assert(War.UnitGuild("target") == nil, "a failing call is nil")
GetGuildInfo = realGuild
STUB.units.target = nil
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_names.test.lua
```

Falla con:

```
LUA ERROR in tests/war_names.test.lua: tests/war_names.test.lua:8: attempt to index a nil value (local 'War')
```

- [ ] **Paso 3: Implementa**


Crea `LevelMates/War.lua` con este contenido completo:

```lua
-- War.lua: the war list (spec 2026-12-01-levelmates-war-list-design, phase 1). Three lists: my own (this account
-- only, never sent), the guild's killers (wk: one record per enemy and per victim; each victim writes their own, the
-- victim or an officer removes it) and the guilds at war (wg: only the guild master and officers). Lookups by name,
-- and what the game says of another player: "Name Surname" (as ns.Me does for me), their guild and class. Every game
-- value goes through ns.Plain: a secret or a failure is "I don't know", never a match.
local _, ns = ...
local War = {}
ns.War = War
local L, C, R, S = ns.L, ns.Comm, ns.Roster, ns.Sync
War.NAME, War.NOTE, War.ZONE = 48, 100, 40

local function me() return ns.Me() end

-- Text for a record: plain, one line, no codes, at most max bytes; nil when nothing is left.
function War.Clean(text, max)
	text = ns.Plain(text)
	if type(text) ~= "string" then return nil end
	text = strtrim(ns.CutUtf8(strtrim((text:gsub("[%c|]", " "))), max))
	if text == "" then return nil end
	return text
end
-- A player's name: cleaned, and "Name-MyRealm" without my realm (the game adds it in some places).
function War.CleanName(name)
	name = War.Clean(name, War.NAME)
	if name and name:find("-", 1, true) then
		local ok, short = pcall(ns.ShortName, name)
		short = ok and War.Clean(short, War.NAME) or nil
		if short then name = short end
	end
	return name
end
-- A class file ("ROGUE") fit for a record, or nil.
function War.ClassWord(c)
	c = ns.Plain(c)
	if type(c) == "string" and #c <= 16 and c:match("^[%u_]+$") then return c end
	return nil
end
function War.UnitIsPlayer(unit)
	local ok, yes = pcall(UnitIsPlayer, unit)
	return ok and ns.Plain(yes) == true
end
-- Another player's name as the guild would write it: "Name Surname" on Forever (the surname comes where the realm
-- would). nil when hidden or unknown.
function War.UnitName(unit)
	local ok, name, second = pcall(UnitName, unit)
	if not ok then return nil end
	name, second = ns.Plain(name), ns.Plain(second)
	if type(name) ~= "string" or name == "" or name == UNKNOWNOBJECT or name == UNKNOWN then return nil end
	if type(second) ~= "string" then second = nil end
	return War.CleanName(ns.JoinName(name, second))
end
-- Another player's guild (the addon never asked it of anyone but "player" before this list: so protected), or nil.
function War.UnitGuild(unit)
	local ok, guild = pcall(GetGuildInfo, unit)
	if not ok then return nil end
	return War.Clean(guild, War.NAME)
end
function War.UnitClass(unit)
	local ok, _, file = pcall(UnitClass, unit)
	return ok and War.ClassWord(file) or nil
end
-- Where I am, for a record or a sighting: the zone's name, else the map's, else "?".
function War.Zone()
	local ok, zone = pcall(GetRealZoneText)
	zone = ok and War.Clean(zone, War.ZONE) or nil
	if zone then return zone end
	local okMap, map = pcall(C_Map.GetBestMapForUnit, "player")
	map = okMap and ns.Plain(map) or nil
	local info = map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
	return War.Clean(info and info.name, War.ZONE) or "?"
end
```

En `LevelMates/LevelMates.toc` (penúltima línea), busca:

```
GuildAnnouncements.lua
```

y sustitúyelo por:

```
GuildAnnouncements.lua
War.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_names.test.lua
```

Salida: `ok tests/war_names.test.lua`.

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/War.lua LevelMates/LevelMates.toc tests/war_names.test.lua
git commit -m "feat(war): safe names, guild and class of other players"
```

### Tarea 5: `War.lua` (2/2): las tres listas, sus registros y permisos

**Files:**
- Modify: `LevelMates/War.lua` (añadir al final)
- Create: `tests/war_lists.test.lua`

Lo que se construye (todo en `ns.War`, tabla `War`):

- **Registros** (`Sync.lua`, `S.Define`): `wk` (un asesino visto por una víctima; id `War.KillerId(enemigo, víctima)` = `NameKey(enemigo) .. "." .. NameKey(víctima)`, 17 caracteres; campos `n c g k w z nt` del spec; 90 días; 300 como mucho) y `wg` (hermandad en guerra; id `NameKey(hermandad)`; campos `n nt`; 180 días; 50 como mucho).
- **Permisos de `wk`**: `idOwner(id, owner)` = la víctima que nombra el id **o un oficial** (los oficiales tienen que poder mandar la lápida `x` de un registro ajeno: `S.Receive` y el manejador de `x` llaman a `idOwner` con el que borra); `accept(f, owner)` = el id es exactamente `KillerId(f.n, owner)` (nadie escribe en nombre de otro ni cambia el enemigo de un id); `may(rec, who)` = la víctima del id o un oficial. `writerOwns = true` hace que, si una víctima vuelve a apuntar tras un borrado de oficial, el dueño vuelva a ser ella (sin eso `S.Receive` dejaría al oficial como dueño, `Sync.lua:142`); `removerOwns = true` como `gan`.
- **Permisos de `wg`**: igual que `gan` (`GuildAnnouncements.lua:11-18`): `idOwner`/`accept`/`may` solo oficiales; `accept` además exige `id == NameKey(n)`.
- **Oficial**: `R.IsOfficer(name) or (name == ns.Me() and R.IAmOfficer())`, el mismo ayudante que `Loot.lua:21` y `GuildAnnouncements.lua:5`.
- **Índice**: `War.Find`, `War.Killers()`, `War.Guilds()`, `War.Personal()` leen un índice que se rehace tras cada cambio (`War.dirty`, evento `LM_WAR_CHANGED`, y `LM_WORLD` por si cambia la hermandad). Un asesino suma los registros de todas sus víctimas (`k` total, `by = { {name, k} }` de más a menos muertes).
- **Mismo jugador**: «Malo» y «Malo Feo» son el mismo si uno de los dos no tiene apellido (un resumen de muerte puede dar solo el nombre); «Malo Feo» y «Malo Bueno» no. Mayúsculas indiferentes. Al apuntar se reutiliza la grafía ya guardada, para que los ids de la hermandad coincidan.
- **Lista personal**: `ns.db.warPersonal[NameKey] = { n, c, g, nt, k, at }`, de la cuenta, nunca se envía.
- **Visto por última vez**: `ns.db.warSeen[NameKey] = { at, z }`, local, se olvida a los 90 días; `War.Seen` pide redibujar la pestaña (`ns.Dirty("war")`, que no hace nada mientras la pestaña no existe).
- `War.AddKiller(name, info)` / `War.AddPersonal(name, info)`: `info = { c, g, nt, kill = true (una muerte más), k (muertes de un registro nuevo) }`; rechazan (con `ns.Say`) un nombre vacío, a mí mismo y a un compañero de hermandad. `War.RemoveKiller(name)` → número de registros quitados (el mío; todos si soy oficial). `War.Declare(name, note)` / `War.Retire(name)` → solo oficiales (también se comprueba al recibir).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_lists.test.lua`:

```lua
-- The war list's three lists: mine (never sent), the guild's killers (each victim writes their own record; the victim
-- or an officer removes it) and the guilds at war (officers only); lookups by "Name Surname"; secrets are no name
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C = ns.War, ns.Comm
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function wk(by, enemy, k, extra)
	local rec = { id = War.KillerId(enemy, by), n = enemy, k = k, w = by, z = "Durotar" }
	for key, v in pairs(extra or {}) do rec[key] = v end
	STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec(rec)), "GUILD", by .. "-Testrealm")
end
local function wg(by, name, note) STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey(name), n = name, nt = note }), "GUILD", by .. "-Testrealm") end
local function x(by, t, id, ahead) STUB.Receive("LVLM2", C.Encode("x", { t = t, id = id, v = GetServerTime() + ahead, e = GetServerTime() + 86400 }), "GUILD", by .. "-Testrealm") end

-- ids and the wire
assert(War.KillerId("Malo Feo", "Tester") == ns.NameKey("Malo Feo") .. "." .. ns.NameKey("Tester") and #War.KillerId("Malo Feo", "Tester") == 17, "enemy key . victim key")
assert(C.Validate("wk", STUB.Rec{ n = "Malo Feo", k = 2, w = "Tester", z = "Mulgore", nt = "nota" }), "wk format")
assert(not C.Validate("wk", STUB.Rec{ n = "Malo Feo", k = 0, w = "Tester", z = "Mulgore" }), "one death at least")
assert(C.Validate("wg", STUB.Rec{ n = "Los Rojos", nt = "nos atacan" }), "wg format")

-- my own record: anyone writes theirs
assert(War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true }))
local f = last("wk")
assert(f and f.id == War.KillerId("Malo Feo", "Tester") and f.n == "Malo Feo" and f.k == 1 and f.w == "Tester" and f.z == "Mulgore"
	and f.c == "ROGUE" and f.g == "Los Rojos" and f.nt == "campea el cruce", "my record, sent")
assert(War.AddKiller("Malo Feo", { kill = true }) and last("wk").k == 2, "one more death")
assert(War.AddKiller("Malo Feo", {}) and last("wk").k == 2 and last("wk").nt == "campea el cruce", "by hand again: same count, the note kept")
assert(not War.AddKiller("Mario") and not War.AddKiller(ns.Me()) and not War.AddKiller("  "), "no guildmate, no me, no blank")

-- everyone's records, summed
wk("Mario", "Malo Feo", 3)
wk("Ana", "Otro Tipo", 1, { nt = "mago" })
local list = War.Killers()
assert(#list == 2 and list[1].n == "Malo Feo" and list[1].k == 5 and War.Victims(list[1]) == "Mario, Tester" and list[1].mine, "summed, most deaths first")
assert(list[2].n == "Otro Tipo" and list[2].nt == "mago" and not list[2].mine, "someone else's")
-- forged: another victim's id, or an id made from another name
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Ana"), n = "Malo Feo", k = 9, w = "Ana", z = "x" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Inocente", k = 9, w = "Mario", z = "x" }), "GUILD", "Mario-Testrealm")
assert(War.Killers()[1].k == 5 and not War.Find("Inocente"), "nobody writes another victim's record or renames one")

-- lookups
local m = War.Find("Malo Feo")
assert(m and m.kind == "wk" and m.shared and m.killer.k == 5 and m.n == "Malo Feo", "found")
assert(War.Find("malo feo") and War.Find("Malo") and War.Find("Malo").n == "Malo Feo", "any case; the name without its surname")
assert(not War.Find("Malo Bueno"), "another surname is another player")
issecretvalue = function(v) return v == "Secreto" end
assert(War.Find("Secreto") == nil and War.CleanName("Secreto") == nil, "a secret is no name")
issecretvalue = nil

-- guilds at war: officers only
wg("Mario", "Los Rojos", "no")
assert(#War.Guilds() == 0, "a member cannot declare war")
wg("Luis", "Los Rojos", "nos atacan")
assert(#War.Guilds() == 1 and War.Guilds()[1].n == "Los Rojos" and War.Guilds()[1].by == "Luis" and War.Guilds()[1].nt == "nos atacan", "an officer can")
local g = War.Find("Cualquiera", "los rojos")
assert(g and g.kind == "wg" and g.shared and g.guild.n == "Los Rojos" and g.n == "Cualquiera", "any member of a guild at war")
assert(War.Find("Malo Feo", "Los Rojos").kind == "wk", "a known killer stays a killer")
x("Mario", "wg", ns.NameKey("Los Rojos"), 50)
assert(#War.Guilds() == 1, "a member cannot end a war")
assert(not War.Declare("Los Azules"), "not an officer: refused at home too")
STUB.iAmOfficer = true
assert(War.Declare("Los Azules", "por si acaso") and last("wg").n == "Los Azules" and last("wg").id == ns.NameKey("Los Azules"), "an officer declares")
assert(not War.Declare(GetGuildInfo("player")), "never on my own guild")
assert(War.Retire("los azules") and not War.Find("X", "Los Azules"), "and ends it")
STUB.iAmOfficer = false

-- removing: the victim's own; an officer, anyone's
x("Ana", "wk", War.KillerId("Malo Feo", "Mario"), 60)
assert(War.Find("Malo Feo").killer.k == 5, "Ana cannot remove Mario's record")
x("Luis", "wk", War.KillerId("Malo Feo", "Mario"), 60)
assert(War.Find("Malo Feo").killer.k == 2, "an officer can")
assert(War.RemoveKiller("Otro Tipo") == 0, "not mine, not an officer: nothing")
assert(War.RemoveKiller("Malo Feo") == 1 and not War.Find("Malo Feo") and last("x").t == "wk", "mine")
wk("Mario", "Malo Feo", 1, { v = GetServerTime() + 120 })
assert(War.Find("Malo Feo").killer.k == 1 and War.Find("Malo Feo").killer.by[1].name == "Mario", "the victim adds it again after an officer removed it")
STUB.iAmOfficer = true
assert(War.RemoveKiller("Otro Tipo") == 1 and not War.Find("Otro Tipo"), "an officer removes anyone's")
STUB.iAmOfficer = false

-- my own list: kept for the account, never sent
local sent = #STUB.sent
assert(War.AddPersonal("Pesado", { nt = "me ganquea", kill = true }) and War.Find("Pesado").kind == "personal" and not War.Find("Pesado").shared, "my list")
assert(War.AddPersonal("pesado", { kill = true }) and War.Personal()[1].k == 2 and War.Personal()[1].n == "Pesado" and War.Personal()[1].nt == "me ganquea", "one more, one spelling")
assert(#STUB.sent == sent, "never sent")
assert(ns.db.warPersonal[ns.NameKey("Pesado")].n == "Pesado", "kept for the account")
assert(War.RemovePersonal("Pesado") and not War.Find("Pesado") and not War.RemovePersonal("Pesado"), "removed")
-- last seen, here only
War.Seen("Malo Feo", "Bosque")
local at, zone = War.LastSeen("Malo Feo")
assert(at == time() and zone == "Bosque" and War.LastSeen("Nadie") == nil, "where and when")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_lists.test.lua
```

Falla con:

```
LUA ERROR in tests/war_lists.test.lua: tests/war_lists.test.lua:18: attempt to call a nil value (field 'KillerId')
```

- [ ] **Paso 3: Implementa**


Añade al final de `LevelMates/War.lua`:

```lua
------------------------------------------------------------------ the lists
War.KILLER_LIFE, War.GUILD_LIFE = 90 * 86400, 180 * 86400   -- from the record's last change
War.MAX_KILLERS, War.MAX_GUILDS = 300, 50
local function officer(name) return R.IsOfficer(name) or (name == me() and R.IAmOfficer()) end
War.Officer = officer
function War.CanDeclare() return officer(me()) end
-- A killer record's id: the enemy's key, a dot, the victim's key (17 characters).
function War.KillerId(enemy, victim) return ns.NameKey(enemy) .. "." .. ns.NameKey(victim) end
local function idEnemy(id) return type(id) == "string" and id:match("^(%x+)%.%x+$") or nil end
local function idVictim(id) return type(id) == "string" and id:match("^%x+%.(%x+)$") or nil end
local function mineId(id) return idVictim(id) == ns.NameKey(me()) end

War.dirty = true
local function changed() War.dirty = true; ns.Fire("LM_WAR_CHANGED") end
S.Define("wk", { class = "board", life = War.KILLER_LIFE, max = War.MAX_KILLERS, relayMax = War.MAX_KILLERS, writerOwns = true, removerOwns = true,
	fields = { n = C.V.text(War.NAME), c = C.V.word(16), g = C.V.text(War.NAME), k = C.V.int(1, 999), w = C.V.text(War.NAME), z = C.V.text(War.ZONE), nt = C.V.text(War.NOTE) },
	required = { "n", "k", "w", "z" },
	-- only the victim the id names writes it, and the id names the enemy it carries; the victim or an officer removes it
	idOwner = function(id, owner) return idVictim(id) == ns.NameKey(owner) or officer(owner) end,
	accept = function(f, owner) return f.id == War.KillerId(f.n, owner) end,
	may = function(rec, who) return idVictim(rec.id) == ns.NameKey(who) or officer(who) end,
	onChange = changed })
S.Define("wg", { class = "board", life = War.GUILD_LIFE, max = War.MAX_GUILDS, relayMax = War.MAX_GUILDS, writerOwns = true, removerOwns = true,
	fields = { n = C.V.text(War.NAME), nt = C.V.text(War.NOTE) }, required = { "n" },
	idOwner = function(_, owner) return officer(owner) end,
	accept = function(f, owner) return officer(owner) and f.id == ns.NameKey(f.n) end,
	may = function(_, who) return officer(who) end,
	onChange = changed })
ns.On("LM_WORLD", function() War.dirty = true end)   -- maybe another guild: another store

local function personal() ns.db.warPersonal = ns.db.warPersonal or {}; return ns.db.warPersonal end

-- The lists as the views and lookups want them, rebuilt after a change. "Name" and "Name Surname" are one player when
-- one of the two has no surname (a death recap may give only the name).
local function firstWord(name) return name:match("^(%S+)") or name end
local function addTo(byName, byFirst, e)
	local low = e.n:lower()
	byName[low] = byName[low] or e
	local f = firstWord(low)
	byFirst[f] = byFirst[f] or {}
	table.insert(byFirst[f], e)
end
local function build()
	local x = { killers = {}, guilds = {}, personal = {}, kByName = {}, kByFirst = {}, gByName = {}, pByName = {}, pByFirst = {} }
	local byKey = {}
	for _, r in ipairs(S.List("wk")) do   -- oldest change first: the newest record's name, class, guild, zone and note win
		local key = idEnemy(r.id)
		if key then
			local e = byKey[key]
			if not e then e = { key = key, k = 0, by = {}, recs = {} }; byKey[key] = e; x.killers[#x.killers + 1] = e end
			local d = r.d
			local k = math.max(1, math.floor(tonumber(d.k) or 1))
			e.n, e.v = d.n, r.v
			e.c, e.g, e.z, e.nt = d.c or e.c, d.g or e.g, d.z or e.z, d.nt or e.nt
			e.k = e.k + k
			e.by[#e.by + 1] = { name = r.o, k = k }
			e.recs[#e.recs + 1] = r
			if mineId(r.id) then e.mine = r end
		end
	end
	table.sort(x.killers, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.n < b.n end)
	for _, e in ipairs(x.killers) do
		table.sort(e.by, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.name < b.name end)
		addTo(x.kByName, x.kByFirst, e)
	end
	for _, r in ipairs(S.List("wg")) do
		local g = { key = r.id, n = r.d.n, nt = r.d.nt, by = r.o, v = r.v }
		x.guilds[#x.guilds + 1] = g
		x.gByName[g.n:lower()] = g
	end
	table.sort(x.guilds, function(a, b) return a.n < b.n end)
	for key, p in pairs(personal()) do
		if type(p) == "table" and type(p.n) == "string" then
			local e = { key = key, n = p.n, c = p.c, g = p.g, nt = p.nt, k = math.max(1, math.floor(tonumber(p.k) or 1)), at = p.at, personal = true }
			x.personal[#x.personal + 1] = e
			addTo(x.pByName, x.pByFirst, e)
		end
	end
	table.sort(x.personal, function(a, b) if a.k ~= b.k then return a.k > b.k end; return a.n < b.n end)
	return x
end
local index
local function idx()
	if War.dirty or not index then index = build(); War.dirty = false end
	return index
end
local function lookup(byName, byFirst, name)
	local low = name:lower()
	if byName[low] then return byName[low] end
	local spaced = low:find(" ", 1, true) ~= nil
	for _, e in ipairs(byFirst[firstWord(low)] or {}) do
		if not spaced or not e.n:find(" ", 1, true) then return e end
	end
	return nil
end

-- What the lists say of a player (and of their guild, when known): nil, or { n = the list's spelling, kind = "wk" (a
-- guild killer) | "wg" (from a guild at war) | "personal" (only on my list), killer, guild, personal, shared = the
-- guild's lists know them (only then a sighting goes out) }. A known killer stays a killer whatever their guild.
function War.Find(name, guild)
	name = War.CleanName(name)
	if not name then return nil end
	local x = idx()
	local killer = lookup(x.kByName, x.kByFirst, name)
	guild = War.Clean(guild, War.NAME)
	local atWar = guild and x.gByName[guild:lower()] or nil
	local mine = lookup(x.pByName, x.pByFirst, name)
	if not (killer or atWar or mine) then return nil end
	return { n = (killer and killer.n) or (mine and mine.n) or name, kind = killer and "wk" or atWar and "wg" or "personal",
		killer = killer, guild = atWar, personal = mine, shared = (killer or atWar) ~= nil }
end
-- The guild's killers, most deaths first: { key, n, c, g, z, nt, k (all victims), v, by = { { name, k } }, recs, mine }.
function War.Killers() return idx().killers end
-- The guilds at war, by name: { key, n, nt, by (who declared), v }.
function War.Guilds() return idx().guilds end
-- My own list, most deaths first: { key, n, c, g, nt, k, at, personal = true }.
function War.Personal() return idx().personal end
function War.Victims(e) local out = {}; for _, b in ipairs(e and e.by or {}) do out[#out + 1] = b.name end; return table.concat(out, ", ") end
function War.MayRemove(e) return e ~= nil and (e.mine ~= nil or officer(me())) end

-- A name fit for the lists, or nil (and why, in chat): not me, not a guildmate.
local function enemyName(name)
	name = War.CleanName(name)
	if not name then ns.Say(L.WAR_BAD_NAME); return nil end
	if ns.Same(name, me()) or R.IsGuildmate(name) then ns.Say(L.WAR_IS_MATE, name); return nil end
	return name
end

-- My own record of a killer on the guild's list (from a click, a command or the death question). info = { c = class
-- file, g = guild, nt = note, kill = true: one more death, k = deaths for a new record }. A new record counts one at least.
function War.AddKiller(name, info)
	info = info or {}
	name = enemyName(name)
	if not name then return false end
	local found = War.Find(name)
	if found and found.killer then name = found.killer.n end   -- one spelling per enemy, so the guild's ids meet
	local id = War.KillerId(name, me())
	local old = S.Get("wk", id)
	local od = old and old.d or {}
	local k = tonumber(od.k)
	if not k then k = tonumber(info.k) or 1 elseif info.kill then k = k + 1 end
	return S.Put("wk", id, { n = name, k = math.min(999, math.max(1, math.floor(k))), w = me(),
		z = (info.kill or not old) and War.Zone() or od.z or War.Zone(),
		c = War.ClassWord(info.c) or od.c, g = War.Clean(info.g, War.NAME) or od.g, nt = War.Clean(info.nt, War.NOTE) or od.nt }) and true or false
end
-- My record of that killer; an officer removes every victim's. How many records went.
function War.RemoveKiller(name)
	local found = War.Find(name)
	local e = found and found.killer
	if not e then return 0 end
	local boss, n = officer(me()), 0
	for _, r in ipairs(e.recs) do
		if (boss or mineId(r.id)) and S.Remove("wk", r.id) then n = n + 1 end
	end
	return n
end

-- My own list: this account only, never sent. info as for AddKiller.
function War.AddPersonal(name, info)
	info = info or {}
	name = enemyName(name)
	if not name then return false end
	local found = War.Find(name)
	if found and found.personal then name = found.personal.n end
	local key = ns.NameKey(name)
	local p = personal()[key]
	if p then
		if info.kill then p.k = math.min(999, math.floor(tonumber(p.k) or 1) + 1) end
	else
		p = { n = name, k = math.min(999, math.max(1, math.floor(tonumber(info.k) or 1))), at = time() }
		personal()[key] = p
	end
	p.c = War.ClassWord(info.c) or p.c
	p.g = War.Clean(info.g, War.NAME) or p.g
	p.nt = War.Clean(info.nt, War.NOTE) or p.nt
	changed()
	return true
end
function War.RemovePersonal(name)
	local found = War.Find(name)
	local e = found and found.personal
	if not e then return false end
	personal()[e.key] = nil
	changed()
	return true
end

-- A guild at war: only the guild master and officers declare or end it (everyone who receives it checks again).
function War.Declare(name, note)
	if not officer(me()) then ns.Say(L.WAR_NOT_OFFICER); return false end
	name = War.Clean(name, War.NAME)
	if not name then ns.Say(L.WAR_BAD_NAME); return false end
	if name:lower() == ns.GuildKey():lower() then ns.Say(L.WAR_OWN_GUILD); return false end
	local old = idx().gByName[name:lower()]
	if old then name = old.n end
	return S.Put("wg", ns.NameKey(name), { n = name, nt = War.Clean(note, War.NOTE) or (old and old.nt) }) and true or false
end
function War.Retire(name)
	if not officer(me()) then ns.Say(L.WAR_NOT_OFFICER); return false end
	name = War.Clean(name, War.NAME)
	local g = name and idx().gByName[name:lower()]
	if not g then return false end
	return S.Remove("wg", g.key) and true or false
end

-- Where a listed enemy was last seen, by me or a guildmate (this account only; forgotten after 90 days).
local function seen() ns.db.warSeen = ns.db.warSeen or {}; return ns.db.warSeen end
function War.Seen(name, zone)
	local s, now = seen(), time()
	s[ns.NameKey(name)] = { at = now, z = War.Clean(zone, War.ZONE) }
	for key, e in pairs(s) do if type(e) ~= "table" or (tonumber(e.at) or 0) < now - War.KILLER_LIFE then s[key] = nil end end
	ns.Dirty("war")
end
function War.LastSeen(name)
	local e = name and seen()[ns.NameKey(name)]
	if type(e) == "table" then return e.at, e.z end
	return nil
end
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_lists.test.lua
```

Salida: `ok tests/war_lists.test.lua`.

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/War.lua tests/war_lists.test.lua
git commit -m "feat(war): personal list, guild killers (wk) and guilds at war (wg) with their permissions"
```

### Tarea 6: `WarWatch.lua` (1/2): detección, calavera/espadas y avisos con anti-spam

**Files:**
- Create: `LevelMates/WarWatch.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `War.lua`)
- Create: `tests/war_watch.test.lua`

`WW.Check(unit)` decide «¿es alguien de las listas?»: jugador (`UnitIsPlayer`), no yo, no un compañero (`R.IsGuildmate`), no de mi propia hermandad, nombre legible; si no, `nil` («no sé», nunca un aviso falso). `WW.Seen(unit)` lo llaman los cuatro eventos (`NAME_PLATE_UNIT_ADDED` con el token de placa, `PLAYER_TARGET_CHANGED` → `"target"`, `UPDATE_MOUSEOVER_UNIT` → `"mouseover"`; `NAME_PLATE_UNIT_REMOVED` solo quita la marca). El anti-spam usa `lastSeen[nombre]`: avisa si hace 5 minutos o más que no lo veía, y cada detección renueva la hora (así «una vez cada 5 minutos, y otra vez si desaparece 5 minutos y reaparece»). La marca se pone con `pcall` (placas protegidas) y solo en placas de gente de las listas. `WW.Remark()` repasa las placas visibles cuando cambian las listas (agrupado en medio segundo para una puesta al día de muchos registros). El sonido exige `warSound` **y** el interruptor general `sound` (como `Help.lua:86`).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_watch.test.lua`:

```lua
-- Someone from the war list near me: a skull (crossed swords for a guild at war) on the nameplate, a notice on screen,
-- the raid warning and a chat line with the note, once per enemy every 5 minutes; nothing for guildmates, NPCs or
-- hidden names; a protected nameplate keeps the notice; each part has its switch; marks follow list changes
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, WW, C, L = ns.War, ns.WarWatch, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
War.AddKiller("Malo Feo", { nt = "campea el cruce" })
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos", nt = "nos atacan" }), "GUILD", "Luis-Testrealm")
War.AddPersonal("Pesado")
STUB.Advance(1)

-- a killer's nameplate: everything, once
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true, classFile = "ROGUE" }
local sounds, printed, screen = #STUB.sounds, #STUB.printed, #UIErrorsFrame.messages
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local plate = C_NamePlate.GetNamePlateForUnit("nameplate1")
assert(plate.lmWar and plate.lmWar:IsShown() and plate.lmWar.texture == WW.SKULL, "the skull")
assert(#STUB.sounds == sounds + 1 and STUB.sounds[#STUB.sounds] == SOUNDKIT.RAID_WARNING, "the raid warning")
local text = string.format(L.WAR_ALERT_KILLER, "Malo Feo", 1, "Tester")
assert(#UIErrorsFrame.messages == screen + 1 and UIErrorsFrame.messages[#UIErrorsFrame.messages] == text, "on screen")
assert(said(printed, text .. " — campea el cruce"), "the chat line with the note")
assert(War.LastSeen("Malo Feo") == time(), "last seen")
-- within 5 minutes (target, mouse-over, the plate again): nothing new
sounds = #STUB.sounds
STUB.units.target = STUB.units.nameplate1; STUB.Fire("PLAYER_TARGET_CHANGED")
STUB.units.mouseover = STUB.units.nameplate1; STUB.Fire("UPDATE_MOUSEOVER_UNIT")
STUB.Advance(200); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#STUB.sounds == sounds, "once in 5 minutes")
-- unseen 5 minutes: again
STUB.Advance(301); STUB.Fire("PLAYER_TARGET_CHANGED")
assert(#STUB.sounds == sounds + 1, "back after 5 minutes unseen")

-- a guild at war's member, not listed: crossed swords and its note
STUB.units.nameplate2 = { name = "Rojo", surname = "Cualquiera", player = true, guild = "Los Rojos" }
printed = #STUB.printed
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
local p2 = C_NamePlate.GetNamePlateForUnit("nameplate2")
assert(p2.lmWar:IsShown() and p2.lmWar.texture == WW.SWORDS, "the swords")
assert(said(printed, string.format(L.WAR_ALERT_GUILD, "Rojo Cualquiera", "Los Rojos") .. " — nos atacan"), "a guild at war's notice")
-- the plate goes: the mark too; a recycled plate for someone else: no mark
STUB.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate2")
assert(not p2.lmWar:IsShown(), "mark gone with the plate")
STUB.units.nameplate2 = { name = "Neutral", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
assert(not p2.lmWar:IsShown(), "a recycled plate loses the mark")
-- my own list: the skull too
STUB.units.nameplate7 = { name = "Pesado", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate7")
assert(C_NamePlate.GetNamePlateForUnit("nameplate7").lmWar:IsShown(), "my own list marks as well")

-- guildmates, NPCs with a listed name, hidden names, people off the lists: nothing, and their plates untouched
STUB.Advance(301)
sounds = #STUB.sounds
STUB.units.nameplate3 = { name = "Mario", player = true }
STUB.units.nameplate4 = { name = "Malo", surname = "Feo" }
STUB.units.nameplate6 = { name = "Nadie", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3"); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate4"); STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate6")
issecretvalue = function(v) return v == "Secreto" end
STUB.units.nameplate5 = { name = "Secreto", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate5")
issecretvalue = nil
assert(#STUB.sounds == sounds, "no notice for guildmates, NPCs, hidden names or strangers")
for _, u in ipairs({ "nameplate3", "nameplate4", "nameplate5", "nameplate6" }) do assert(not C_NamePlate.GetNamePlateForUnit(u).lmWar, "untouched: " .. u) end

-- a protected nameplate: no skull, the notice still
local real = C_NamePlate.GetNamePlateForUnit
C_NamePlate.GetNamePlateForUnit = function() error("protected") end
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
C_NamePlate.GetNamePlateForUnit = real
assert(#STUB.sounds == sounds + 1, "the notice without the skull")

-- each part off
STUB.Advance(301)
local st = ns.db.settings
st.warSkull, st.warScreen, st.warSound, st.warChat = false, false, false, false
sounds, printed, screen = #STUB.sounds, #STUB.printed, #UIErrorsFrame.messages
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(not plate.lmWar:IsShown() and #UIErrorsFrame.messages == screen and #STUB.sounds == sounds and not said(printed, "Malo Feo"), "each part can be turned off")
st.warSkull, st.warScreen, st.warSound, st.warChat = true, true, true, true
-- the game's sound switch silences it too
STUB.Advance(301); st.sound = false; sounds = #STUB.sounds
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
assert(#STUB.sounds == sounds, "Sound off: no raid warning")
st.sound = true

-- the lists change while a plate is shown: its mark follows, with no notice
STUB.units.nameplate8 = { name = "Nuevo", surname = "Malo", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate8")
local p8 = C_NamePlate.GetNamePlateForUnit("nameplate8")
assert(not p8.lmWar, "not listed yet")
sounds = #STUB.sounds
War.AddKiller("Nuevo Malo")
STUB.Advance(1)
assert(p8.lmWar and p8.lmWar:IsShown() and #STUB.sounds == sounds, "marked once added, no notice")
War.RemoveKiller("Nuevo Malo")
STUB.Advance(1)
assert(not p8.lmWar:IsShown(), "unmarked once removed")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_watch.test.lua
```

Falla con:

```
LUA ERROR in tests/war_watch.test.lua: tests/war_watch.test.lua:20: the skull
```

- [ ] **Paso 3: Implementa**


Crea `LevelMates/WarWatch.lua` con este contenido completo:

```lua
-- WarWatch.lua: someone from the war list near me (their nameplate, my target, the unit under the mouse). A skull over
-- a listed player's nameplate (crossed swords for a guild at war), a notice in the middle of the screen, the raid
-- warning and a chat line with the note: once per enemy every 5 minutes (again only after 5 minutes unseen), each part
-- with its switch in Options > Notices. Spec 2026-12-01-levelmates-war-list-design (decision 4).
local _, ns = ...
local WW = {}
ns.WarWatch = WW
local L, R, War = ns.L, ns.Roster, ns.War
WW.ALERT_GAP = 300
WW.SKULL = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
WW.SWORDS = "Interface\\Icons\\Ability_DualWield"
local lastSeen = {}   -- [the list's name] = GetTime() when I last saw them

-- unit: what the lists say of that player, or nil (not a player, me, a guildmate, a hidden name: "I don't know").
function WW.Check(unit)
	if type(unit) ~= "string" or not War.UnitIsPlayer(unit) then return nil end
	local name = War.UnitName(unit)
	if not name or ns.Same(name, ns.Me()) or R.IsGuildmate(name) then return nil end
	local guild = War.UnitGuild(unit)
	if guild and guild == ns.GuildKey() then return nil end
	local match = War.Find(name, guild)
	if match then match.unit, match.g = unit, guild end
	return match
end

-- The mark over a nameplate: a skull, crossed swords for a guild at war, or none. A protected plate (some zones) is
-- left alone and the notice goes on without it; plates of people off the lists are never touched.
function WW.Mark(unit, match)
	if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return false end
	return pcall(function()
		local plate = C_NamePlate.GetNamePlateForUnit(unit)
		if not plate then return end
		local show = match ~= nil and ns.db.settings.warSkull
		if not plate.lmWar then
			if not show then return end
			plate.lmWar = plate:CreateTexture(nil, "OVERLAY")
			plate.lmWar:SetSize(22, 22)
			plate.lmWar:SetPoint("BOTTOM", plate, "TOP", 0, 2)
		end
		if show and match.kind == "wg" then
			plate.lmWar:SetTexture(WW.SWORDS); plate.lmWar:SetTexCoord(0.08, 0.92, 0.08, 0.92); plate.lmWar:Show()
		elseif show then
			plate.lmWar:SetTexture(WW.SKULL); plate.lmWar:SetTexCoord(0, 1, 0, 1); plate.lmWar:Show()
		else
			plate.lmWar:Hide()
		end
	end) == true
end

-- The notice's text and the list's note.
function WW.Describe(match)
	local text
	if match.kind == "wk" then text = string.format(L.WAR_ALERT_KILLER, match.n, match.killer.k, War.Victims(match.killer))
	elseif match.kind == "wg" then text = string.format(L.WAR_ALERT_GUILD, match.n, match.guild.n)
	else text = string.format(L.WAR_ALERT_MINE, match.n, match.personal.k) end
	local note = (match.killer and match.killer.nt) or (match.guild and match.guild.nt) or (match.personal and match.personal.nt)
	return text, note
end
function WW.Alert(match)
	local st = ns.db.settings
	local text, note = WW.Describe(match)
	if st.warScreen and UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.25, 0.2) end
	if st.warSound and st.sound and PlaySound then pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959) end
	if st.warChat then ns.Chat("%s", note and (text .. " — " .. note) or text) end
end

-- Every nameplate that appears, my new target, the unit under the mouse. True when it was a notice.
function WW.Seen(unit)
	local match = WW.Check(unit)
	if unit:find("^nameplate") then WW.Mark(unit, match) end
	if not match then return false end
	local now, key = GetTime(), match.n
	local fresh = not lastSeen[key] or now - lastSeen[key] >= WW.ALERT_GAP
	lastSeen[key] = now
	War.Seen(match.n, War.Zone())
	if fresh then WW.Alert(match) end
	return fresh
end

-- The lists changed: the marks on the plates now shown follow (no notice: the list changed, nobody new is near).
function WW.Remark()
	if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and ns.List(plates) or {}) do
		local okUnit, unit = pcall(function() return plate.namePlateUnitToken end)
		unit = okUnit and ns.Plain(unit) or nil
		if type(unit) == "string" then WW.Mark(unit, WW.Check(unit)) end
	end
end
local remarkDue = false
ns.On("LM_WAR_CHANGED", function()   -- a burst of records (a catch-up) remarks once
	if remarkDue then return end
	remarkDue = true
	C_Timer.After(0.5, function() remarkDue = false; WW.Remark() end)
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("NAME_PLATE_UNIT_ADDED"); ev:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
ev:RegisterEvent("PLAYER_TARGET_CHANGED"); ev:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
ev:SetScript("OnEvent", function(_, event, unit)
	if not ns.db then return end
	if event == "NAME_PLATE_UNIT_REMOVED" then WW.Mark(unit, nil)
	elseif event == "NAME_PLATE_UNIT_ADDED" then WW.Seen(unit)
	elseif event == "PLAYER_TARGET_CHANGED" then WW.Seen("target")
	else WW.Seen("mouseover") end
end)
```

En `LevelMates/LevelMates.toc` (tras `War.lua`), busca:

```
War.lua
```

y sustitúyelo por:

```
War.lua
WarWatch.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_watch.test.lua
```

Salida: `ok tests/war_watch.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/rares.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/WarWatch.lua LevelMates/LevelMates.toc tests/war_watch.test.lua
git commit -m "feat(war): nameplate marks and notices for listed enemies, once every 5 minutes"
```

### Tarea 7: `WarWatch.lua` (2/2): avistamientos `ws` para la hermandad, con deduplicación y enlace de ruta

**Files:**
- Modify: `LevelMates/WarWatch.lua` (línea 8, `WW.Seen` y un bloque nuevo antes de `WW.Remark`)
- Create: `tests/war_sightings.test.lua`

Mensaje suelto `ws` (no se guarda): `n` (48), `z` zona (40), `x`/`y` en milésimas (0-1000) y `m` mapa, solo si comparto mi posición, y `g` (la hermandad del enemigo, opcional: añadido al spec para que quien recibe sepa que es de una hermandad en guerra). `C.Send("ws", …)` sin `hold`: dentro de una instancia ni se intenta. Reglas: quien envía no repite el mismo enemigo en 5 min (`sentAt`), no envía si ya lo oyó en los últimos 2 min (`heardAt`), quien recibe no lo muestra dos veces en 5 min (`shownAt`); solo cuenta si viene de un compañero y si sus propias listas de la hermandad lo conocen (`War.Find(n, g).shared`). El enlace de ruta es `ns.Rares.Link(m, x/10, y/10)`, que `Rares.lua` ya sabe abrir (EventRegistry «SetItemRef»).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_sightings.test.lua`:

```lua
-- Sightings: someone from the guild's lists I see goes to the guild (ws) at most once per enemy every 5 minutes, never
-- from inside an instance, never from my own list, not when a guildmate said it in the last 2 minutes; a guildmate's
-- is a chat line with a waypoint, once per enemy every 5 minutes, on screen only when asked
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, C, L = ns.War, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function count(kind, from) local n = 0; for i = (from or 0) + 1, #STUB.sent do if (C.Decode(STUB.sent[i].msg)) == kind then n = n + 1 end end; return n end
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local function ws(by, f) STUB.Receive("LVLM2", C.Encode("ws", f), "GUILD", by .. "-Testrealm") end
assert(C.Validate("ws", { n = "Malo Feo", z = "Mulgore", x = 425, y = 610, m = 1412, g = "Los Rojos" }) and C.Validate("ws", { n = "Malo Feo", z = "Mulgore" }), "ws format")
assert(not C.Validate("ws", { n = "Malo Feo" }) and not C.Validate("ws", { n = "Malo Feo", z = "Mulgore", x = 1001 }), "zone required, thousandths")
War.AddKiller("Malo Feo", { nt = "campea el cruce" })
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos" }), "GUILD", "Luis-Testrealm")
War.AddPersonal("Pesado")
STUB.Advance(1)

-- seen by me: one sighting, my zone and position
STUB.pos = { 0.425, 0.61 }
STUB.units.nameplate1 = { name = "Malo", surname = "Feo", player = true }
local n = #STUB.sent
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local f = last("ws")
assert(count("ws", n) == 1 and f.n == "Malo Feo" and f.z == "Mulgore" and f.m == 1412 and f.x == 425 and f.y == 610 and f.g == nil, "the sighting")
n = #STUB.sent
STUB.units.target = STUB.units.nameplate1; STUB.Fire("PLAYER_TARGET_CHANGED"); STUB.Advance(299); STUB.Fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 0, "not again within 5 minutes")
STUB.Advance(2); STUB.Fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 1, "again after 5 minutes")
-- a guild at war's member: with the guild; my own list, instances: never
n = #STUB.sent
STUB.units.nameplate2 = { name = "Rojo", surname = "Cualquiera", player = true, guild = "Los Rojos" }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
assert(count("ws", n) == 1 and last("ws").n == "Rojo Cualquiera" and last("ws").g == "Los Rojos", "a guild at war, with its guild")
n = #STUB.sent
STUB.units.nameplate3 = { name = "Pesado", player = true }
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
assert(count("ws", n) == 0, "my own list never goes out")
STUB.Advance(301); STUB.inInstance = true
STUB.Fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
STUB.inInstance = false
assert(count("ws", n) == 0, "never from inside an instance")
-- not sharing my position: the zone only
STUB.Advance(1); ns.db.settings.sharePos = false
STUB.Fire("PLAYER_TARGET_CHANGED")
f = last("ws")
assert(count("ws", n) == 1 and f.z == "Mulgore" and f.m == nil and f.x == nil and f.y == nil, "the zone only")
ns.db.settings.sharePos = true

-- a guildmate's sighting: a chat line with the waypoint, once in 5 minutes; off the screen unless asked
local p, screen = #STUB.printed, #UIErrorsFrame.messages
ws("Mario", { n = "Malo Feo", z = "Bosque de Argénteos", m = 1421, x = 300, y = 400 })
local line = said(p, "Bosque de Argénteos")
assert(line and line:find(string.format(L.WAR_SIGHTED, "Malo Feo", string.format(L.WAR_WHO_KILLER, "Tester"), "Bosque de Argénteos", "Mario"), 1, true)
	and line:find("|Haddon:LevelMates:way:1421:30.0:40.0|h", 1, true), "the line with its link")
assert(#UIErrorsFrame.messages == screen and select(1, War.LastSeen("Malo Feo")) == time(), "off the screen by default; last seen")
p = #STUB.printed
ws("Ana", { n = "Malo Feo", z = "Bosque de Argénteos" })
assert(not said(p, "Bosque de Argénteos"), "once in 5 minutes")
-- heard it: mine does not go for 2 minutes (my own notice still comes)
STUB.Advance(301)
n = #STUB.sent
ws("Ana", { n = "Malo Feo", z = "Durotar" })
STUB.Fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 0, "the guild heard it already")
STUB.Advance(121); STUB.Fire("PLAYER_TARGET_CHANGED")
assert(count("ws", n) == 1, "after 2 minutes, mine goes")
-- strangers, names off the guild's lists, my own list: nothing; a guild at war's member, by their guild
STUB.Advance(301); p = #STUB.printed
ws("Nadie", { n = "Malo Feo", z = "Tirisfal" })
ws("Mario", { n = "Inocente", z = "Tirisfal" })
ws("Mario", { n = "Pesado", z = "Tirisfal" })
assert(not said(p, "Tirisfal"), "guildmates only, the guild's lists only")
ws("Mario", { n = "Otro Rojo", z = "Tirisfal", g = "Los Rojos" })
assert(said(p, string.format(L.WAR_WHO_GUILD, "Los Rojos")), "a guild at war's member")
-- on screen when asked; nothing with the chat line off
ns.db.settings.warSightScreen = true; STUB.Advance(301)
ws("Mario", { n = "Malo Feo", z = "Tirisfal" })
assert(UIErrorsFrame.messages[#UIErrorsFrame.messages]:find("Malo Feo", 1, true), "on screen when asked")
ns.db.settings.warSightScreen, ns.db.settings.warChat = false, false
STUB.Advance(301); p = #STUB.printed
ws("Mario", { n = "Malo Feo", z = "Elwynn" })
assert(not said(p, "Elwynn"), "chat line off")
ns.db.settings.warChat = true
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_sightings.test.lua
```

Falla con:

```
LUA ERROR in tests/war_sightings.test.lua: tests/war_sightings.test.lua:13: ws format
```

- [ ] **Paso 3: Implementa**


En `LevelMates/WarWatch.lua` (línea 8), busca:

```lua
local L, R, War = ns.L, ns.Roster, ns.War
```

y sustitúyelo por:

```lua
local L, C, R, War = ns.L, ns.Comm, ns.Roster, ns.War
```

En `LevelMates/WarWatch.lua` (final de `WW.Seen`), busca:

```lua
	if fresh then WW.Alert(match) end
	return fresh
```

y sustitúyelo por:

```lua
	if fresh then WW.Alert(match) end
	if match.shared then WW.Send(match) end   -- the guild's lists only: my own list is never told
	return fresh
```

En `LevelMates/WarWatch.lua` (antes del comentario de `WW.Remark`), busca:

```lua
-- The lists changed: the marks
```

y sustitúyelo por:

```lua
------------------------------------------------------------------ sightings
-- ws: "Fulano seen in <zone>" to the guild, for the guild's lists only, never from inside an instance (the guild
-- channel refuses it there). At most one per enemy every 5 minutes from me, none when a guildmate told it in the last
-- 2; a guildmate's is shown once per enemy every 5 minutes, with a [Waypoint] link as the rares' (Rares.lua opens it).
WW.SEND_GAP, WW.HEARD_GAP, WW.SHOW_GAP = 300, 120, 300
local sentAt, heardAt, shownAt = {}, {}, {}
C.SCHEMA.ws = { n = C.V.text(War.NAME), z = C.V.text(War.ZONE), x = C.V.int(0, 1000), y = C.V.int(0, 1000), m = C.V.int(1, 100000), g = C.V.text(War.NAME) }
C.REQUIRED.ws = { "n", "z" }

-- My map and position in thousandths, only while I share my position; nil otherwise.
local function position()
	if not ns.db.settings.sharePos then return nil end
	local ok, mapId = pcall(C_Map.GetBestMapForUnit, "player")
	mapId = ok and ns.Plain(mapId) or nil
	if type(mapId) ~= "number" or mapId < 1 or mapId > 100000 then return nil end
	local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapId, "player")
	if not okPos or not pos then return nil end
	local okXY, x, y = pcall(function() return pos:GetXY() end)
	x, y = okXY and ns.Plain(x) or nil, okXY and ns.Plain(y) or nil
	if type(x) ~= "number" or type(y) ~= "number" or x < 0 or x > 1 or y < 0 or y > 1 then return nil end
	return mapId, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
end

function WW.Send(match)
	if IsInInstance and IsInInstance() then return false end
	local now, key = GetTime(), match.n
	if sentAt[key] and now - sentAt[key] < WW.SEND_GAP then return false end
	if heardAt[key] and now - heardAt[key] < WW.HEARD_GAP then return false end   -- the guild heard it already
	local f = { n = match.n, z = War.Zone(), g = match.g }
	local mapId, x, y = position()
	if mapId then f.m, f.x, f.y = mapId, x, y end
	if C.Send("ws", f) then sentAt[key] = now; return true end
	return false
end

-- "killer of Ana, Mario" or "Los Rojos, at war".
function WW.Who(match)
	if match.killer then return string.format(L.WAR_WHO_KILLER, War.Victims(match.killer)) end
	return string.format(L.WAR_WHO_GUILD, match.guild.n)
end

C.OnMessage("ws", function(f, sender)
	if not R.IsGuildmate(sender) then return end
	local match = War.Find(f.n, f.g)
	if not (match and match.shared) then return end
	local now, key = GetTime(), match.n
	heardAt[key] = now
	War.Seen(match.n, f.z)
	if shownAt[key] and now - shownAt[key] < WW.SHOW_GAP then return end
	shownAt[key] = now
	local st = ns.db.settings
	local text = string.format(L.WAR_SIGHTED, match.n, WW.Who(match), f.z, sender)
	if st.warChat then
		local link = f.m and f.x and f.y and ns.Rares.Link(f.m, f.x / 10, f.y / 10) or nil
		ns.Chat("%s", link and (text .. " " .. link) or text)
	end
	if st.warSightScreen and UIErrorsFrame then UIErrorsFrame:AddMessage(text, 1, 0.25, 0.2) end
end)

-- The lists changed: the marks
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_sightings.test.lua
```

Salida: `ok tests/war_sightings.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_watch.test.lua
node tools/run-lua-test.mjs LevelMates tests/rares.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/WarWatch.lua tests/war_sightings.test.lua
git commit -m "feat(war): sightings to the guild with dedupe and a waypoint link"
```

### Tarea 8: `policy.test.mjs`: `C_DeathRecap` solo en `WarDeath.lua`

**Files:**
- Modify: `tests/policy.test.mjs:18` (tras la comprobación de APIs de combate)

Una sola regla nueva: una línea con `C_DeathRecap` en cualquier `.lua` del addon que no sea `WarDeath.lua` hace fallar la política. Ojo al escribir comentarios: ningún otro archivo puede ni nombrarlo. Se prueba con un directorio temporal de dos archivos (la prueba de política acepta un directorio como argumento y se salta las comprobaciones de `Bindings.xml` y `Dungeons.lua` cuando no existen).

- [ ] **Paso 1: Escribe la prueba que falla**

Un directorio temporal con dos archivos que nombran `C_DeathRecap`: `Other.lua` debe fallar, `WarDeath.lua` no. Ejecuta:

```bash
tmp=$(mktemp -d) && printf 'local ids = C_DeathRecap.GetRecapIDs()\n' > "$tmp/Other.lua" && cp "$tmp/Other.lua" "$tmp/WarDeath.lua" && node tests/policy.test.mjs "$tmp"; echo "exit $?"; rm -rf "$tmp"
```

Hoy imprime `ok policy` y `exit 0`: la regla no existe todavía (eso es el fallo).

- [ ] **Paso 2: Implementa**

En `tests/policy.test.mjs` (línea 18), busca:

```js
    if (/COMBAT_LOG_EVENT|UNIT_SPELLCAST|UNIT_AURA|C_UnitAuras|C_Spell\.GetSpellCooldown/.test(line)) { bad++; console.error(`${f}:${i + 1}: combat API: ${line.trim()}`); }
```

y sustitúyelo por:

```js
    if (/COMBAT_LOG_EVENT|UNIT_SPELLCAST|UNIT_AURA|C_UnitAuras|C_Spell\.GetSpellCooldown/.test(line)) { bad++; console.error(`${f}:${i + 1}: combat API: ${line.trim()}`); }
    // the one written exception (spec 2026-12-01, README Privacy): the death recap, read once after dying, only in WarDeath.lua
    if (/C_DeathRecap/.test(line) && f !== 'WarDeath.lua') { bad++; console.error(`${f}:${i + 1}: C_DeathRecap outside WarDeath.lua: ${line.trim()}`); }
```

- [ ] **Paso 3: Comprueba que ahora pasa**

Vuelve a ejecutar el comando del paso 1. Debe imprimir exactamente una línea de error, la de `Other.lua`, y salir con 1:

```
Other.lua:1: C_DeathRecap outside WarDeath.lua: local ids = C_DeathRecap.GetRecapIDs()
exit 1
```

Y sobre el addon real:

```bash
node tests/policy.test.mjs
```

Salida: `ok policy`.

- [ ] **Paso 4: Commit**

```bash
git add tests/policy.test.mjs
git commit -m "test(war): C_DeathRecap allowed only in WarDeath.lua"
```

### Tarea 9: `WarDeath.lua`: quién me mató (resumen de muerte, solo tras morir)

**Files:**
- Create: `LevelMates/WarDeath.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `WarWatch.lua`)
- Create: `tests/war_death.test.lua`

Lógica (la de DeathList, sin copiar su código): 0,5 s después de `PLAYER_DEAD`, fuera de campos de batalla y arenas (`select(2, IsInInstance())` es `"pvp"` o `"arena"`), se lee el último resumen (`C_DeathRecap.GetRecapIDs()` → el id mayor, porque el cliente puede listarlos del más nuevo al más viejo → `C_DeathRecap.GetRecapEvents(id)`). Si el id es el mismo que la vez anterior (esta muerte no dejó resumen), nada. El asesino es el jugador (GUID `Player-…`) del evento más cercano a la muerte (el evento más reciente del resumen) dentro de sus últimos 20 s: no depende del orden de la lista. Todo con `pcall` y `ns.Plain`. Los nombres de campo (`sourceName`, `sourceGUID`, `timestamp`) son los del resumen de Blizzard **y se confirman en la prueba en el juego 1**: si en Forever son otros, solo cambia `WD.KillerOf`. Si el asesino ya está en la lista de la hermandad, suma la muerte a mi registro y lo dice en el chat (local); si no, y la opción `warAsk` está encendida, lanza `ns.Fire("LM_WAR_KILLED_BY", { n, c, g })` (la tarea 12 lo pregunta). El id leído se guarda solo en memoria: los ids del resumen son de la sesión.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_death.test.lua`:

```lua
-- Dying to a player: the death recap (a fake C_DeathRecap here) names the player closest to the death within 20 s;
-- a question is offered (LM_WAR_KILLED_BY), never in battlegrounds or arenas, never for an empty, hidden or repeated
-- recap; a killer already on the guild's list counts one more death at once and says so
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, WD, C, L = ns.War, ns.WarDeath, ns.Comm, ns.L
local function last(kind) for i = #STUB.sent, 1, -1 do local k, f = C.Decode(STUB.sent[i].msg); if k == kind then return f end end end
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local asked = {}
ns.On("LM_WAR_KILLED_BY", function(k) asked[#asked + 1] = k end)
local function die(events)
	if events then STUB.recaps[#STUB.recaps + 1] = { id = #STUB.recaps + 1, events = events } end
	STUB.Fire("PLAYER_DEAD"); STUB.Advance(1)
end
local function hit(name, guid, t) return { sourceName = name, sourceGUID = guid, timestamp = t } end

-- the player closest to the death, within its last 20 seconds
die({ hit("Lobo", "Creature-0-1", 1000), hit("Malo Feo", "Player-1-A", 1010), hit("Otro", "Player-1-B", 985), hit("Lobo", "Creature-0-1", 1012) })
assert(#asked == 1 and asked[1].n == "Malo Feo" and WD.Last() == "Malo Feo", "asked about the killer")
assert(WD.KillerOf({ hit("Otro", "Player-1-B", 950), hit("Lobo", "Creature-0-1", 1000) }) == nil, "more than 20 s before the death: no killer")
assert(WD.KillerOf({}) == nil and WD.KillerOf({ hit("Malo-" .. GetRealmName(), "Player-1-A", 5) }).n == "Malo", "empty; my realm cut")
-- the same recap again (a death that left none), an empty one, one with no player: no question
die(); die({}); die({ hit("Lobo", "Creature-0-1", 2000) })
assert(#asked == 1, "no killer, no question")
-- hidden values and failing calls: no question, no error
issecretvalue = function(v) return v == "Secreto" end
die({ hit("Secreto", "Player-1-S", 3000) })
local SECRET = {}
issecretvalue = function(v) return v == SECRET end
local realIds, realEvents = C_DeathRecap.GetRecapIDs, C_DeathRecap.GetRecapEvents
C_DeathRecap.GetRecapIDs = function() return SECRET end
die({ hit("Rival", "Player-1-R", 3100) })
C_DeathRecap.GetRecapIDs = realIds
C_DeathRecap.GetRecapEvents = function() error("hidden") end
die({ hit("Rival", "Player-1-R", 3200) })
C_DeathRecap.GetRecapEvents = realEvents
issecretvalue = nil
assert(#asked == 1 and #STUB.handled == 0, "hidden or failing: nothing, and no error")
-- battlegrounds and arenas: never
STUB.inInstance, STUB.instanceType = true, "pvp"
die({ hit("Rival", "Player-1-R", 4000) })
STUB.instanceType = "arena"
die({ hit("Rival", "Player-1-R", 4100) })
STUB.inInstance, STUB.instanceType = nil, nil
assert(#asked == 1, "never in battlegrounds or arenas")
-- a guildmate (a duel gone wrong): no question
die({ hit("Mario", "Player-1-M", 5000) })
assert(#asked == 1, "a guildmate is no enemy")
-- the question off: none, the killer still remembered
ns.db.settings.warAsk = false
die({ hit("Pesado", "Player-1-P", 6000) })
assert(#asked == 1 and WD.Last() == "Pesado", "the option off: no question, the last killer kept")
ns.db.settings.warAsk = true
-- my target is the killer: its class and guild come along
STUB.units.target = { name = "Nuevo", player = true, classFile = "MAGE", guild = "Los Rojos" }
die({ hit("Nuevo", "Player-1-N", 7000) })
assert(asked[2] and asked[2].n == "Nuevo" and asked[2].c == "MAGE" and asked[2].g == "Los Rojos", "class and guild from the target")
STUB.units.target = nil
-- already on the guild's list: one more death on my own record, said in chat, no question
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Malo Feo", k = 3, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
local p = #STUB.printed
die({ hit("Malo Feo", "Player-1-A", 8000) })
local f = last("wk")
assert(#asked == 2 and f.id == War.KillerId("Malo Feo", "Tester") and f.k == 1, "my own record of it, no question")
assert(said(p, string.format(L.WAR_DEATH_AGAIN, "Malo Feo", 4)), "said in chat")
die({ hit("Malo Feo", "Player-1-A", 9000) })
assert(last("wk").k == 2 and War.Find("Malo Feo").killer.k == 5, "and again")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_death.test.lua
```

Falla con:

```
LUA ERROR in tests/war_death.test.lua: tests/war_death.test.lua:20: asked about the killer
```

- [ ] **Paso 3: Implementa**


Crea `LevelMates/WarDeath.lua` con este contenido completo:

```lua
-- WarDeath.lua: who killed me. The only piece of the addon that reads the death recap (C_DeathRecap): once, half a
-- second after PLAYER_DEAD, never in a battleground or an arena, never during a fight and never for anything else.
-- It is the one written exception to "nothing from combat" (spec 2026-12-01-levelmates-war-list-design; README,
-- Privacy; tests/policy.test.mjs allows the call only in this file). The killer is the player closest to the death
-- within its last 20 seconds; an empty, hidden or repeated recap is no killer. A killer already on the guild's list
-- counts one more death at once; anyone else is offered to the lists (WarView asks).
local _, ns = ...
local WD = {}
ns.WarDeath = WD
local L, R, War = ns.L, ns.Roster, ns.War
WD.DELAY, WD.WINDOW = 0.5, 20
WD.SKIP = { pvp = true, arena = true }   -- instance kinds whose deaths are the game's own fights
local lastId   -- the recap read last: a later death that left none still finds this one

local function inBattleground()
	local ok, _, kind = pcall(IsInInstance)
	return ok and WD.SKIP[ns.Plain(kind) or ""] == true
end

-- The newest recap: its id and its events (a list, maybe empty), or nil.
local function latest()
	if not (C_DeathRecap and C_DeathRecap.GetRecapIDs and C_DeathRecap.GetRecapEvents) then return nil end
	local ok, ids = pcall(C_DeathRecap.GetRecapIDs)
	ids = ok and ns.List(ids) or {}
	local id = ns.Plain(ids[#ids])
	if type(id) ~= "number" then return nil end
	local okEvents, events = pcall(C_DeathRecap.GetRecapEvents, id)
	return id, okEvents and ns.List(events) or {}
end

local function playerGuid(guid) guid = ns.Plain(guid); return type(guid) == "string" and guid:find("^Player%-") ~= nil end
-- A recap's killer: { n } of the player whose event is the closest to the death (the newest event of the recap) and at
-- most 20 s before it; nil when there is none. The fields are the ones Blizzard's death recap reads (sourceName,
-- sourceGUID, timestamp): checked in the game (spec, in-game test 1).
function WD.KillerOf(events)
	local death
	for _, e in ipairs(events or {}) do
		local t = type(e) == "table" and ns.Plain(e.timestamp) or nil
		if type(t) == "number" and (not death or t > death) then death = t end
	end
	if not death then return nil end
	local name, at
	for _, e in ipairs(events) do
		if type(e) == "table" then
			local t, who = ns.Plain(e.timestamp), War.CleanName(e.sourceName)
			if type(t) == "number" and who and death - t <= WD.WINDOW and playerGuid(e.sourceGUID) and (not at or t > at) then name, at = who, t end
		end
	end
	return name and { n = name } or nil
end

-- The last killer read, for /lm guerra apuntar with no name and no target.
function WD.Last() return WD.last and WD.last.n or nil end

function WD.OnDead()
	if not ns.db or inBattleground() then return end
	local ok, id, events = pcall(latest)
	if not ok or not id or id == lastId then return end   -- nothing to read, or an earlier death's recap
	lastId = id
	local okKiller, killer = pcall(WD.KillerOf, events)
	if not okKiller or not killer or ns.Same(killer.n, ns.Me()) or R.IsGuildmate(killer.n) then return end
	if War.UnitName("target") == killer.n then killer.c, killer.g = War.UnitClass("target"), War.UnitGuild("target") end
	WD.last = { n = killer.n, at = GetTime() }
	local found = War.Find(killer.n)
	if found and found.killer then   -- already on the guild's list: one more death, no question
		War.AddKiller(found.killer.n, { kill = true, c = killer.c, g = killer.g })
		local now = War.Find(found.killer.n)
		if now and now.killer then ns.Chat(L.WAR_DEATH_AGAIN, now.killer.n, now.killer.k) end
		return
	end
	if ns.db.settings.warAsk then ns.Fire("LM_WAR_KILLED_BY", killer) end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_DEAD")
ev:SetScript("OnEvent", function() C_Timer.After(WD.DELAY, WD.OnDead) end)
```

En `LevelMates/LevelMates.toc` (tras `WarWatch.lua`), busca:

```
WarWatch.lua
```

y sustitúyelo por:

```
WarWatch.lua
WarDeath.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_death.test.lua
```

Salida: `ok tests/war_death.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tests/policy.test.mjs
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/WarDeath.lua LevelMates/LevelMates.toc tests/war_death.test.lua
git commit -m "feat(war): read who killed me from the death recap, once, after dying"
```

### Tarea 10: Pestaña Hermandad → Guerra: enganche en `Board.lua` y filas de `WarView.lua`

**Files:**
- Modify: `LevelMates/Board.lua` (17 puntos de enganche, líneas citadas en cada paso)
- Create: `LevelMates/WarView.lua`
- Modify: `LevelMates/LevelMates.toc` (tras `WarDeath.lua`)
- Create: `tests/war_view.test.lua`

`Board.lua` (2966 líneas) dibuja todas las pestañas con las mismas 20 filas de cinco columnas (`r.icon`, `r.name`, `r.level`, `r.zone`, `r.group`, `r.xph`). Cada subpestaña se engancha en los mismos sitios que `announcements`. Para no meter más código en `Board.lua`, la pestaña vive en `WarView.lua` y `Board.lua` solo la llama; para eso se exportan cuatro ayudas locales (`ClearRow`, `RowBg`, `SetClassIcon`, `ClassColor`). Con 11 subpestañas de 72 px: 11·72 + 10·4 + 2·24 = 880 ≤ 900 (`tests/guild_ui.test.lua` lo comprueba). El botón «Apuntar asesino»/«Declarar guerra» llama a `WV.AskAdd`/`WV.AskDeclare`, que llegan en la tarea 11; esta tarea no los pulsa. Los números de línea son los del archivo original: cada cambio desplaza los siguientes, así que localiza cada punto por el texto citado (cada ancla aparece una sola vez en el archivo).

**Interfaz.** Produce: `ns.WarView` con `WV.view` (`"killers"`|`"guilds"`), `WV.mine`, `WV.Visible(search)`, `WV.Headers()`, `WV.EmptyText()`, `WV.Fill(rows, list)`, `WV.Build(f)`, `WV.RefreshButtons(shown)`, `WV.viewButton`, `WV.mineButton`, `WV.addButton`; en `Board.lua`: `B.WARCOLS`, `B.ClearRow`, `B.RowBg`, `B.SetClassIcon`, `B.ClassColor`, página `B.warPage`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_view.test.lua`:

```lua
-- Guild > War: a sub-section before Recruit (the eleven still fit in the book), its own columns and empty texts, the
-- guild's killers summed with their victims, "My list", the guilds at war, the buttons each view shows, pages
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, WV, C, L = ns.Board, ns.War, ns.WarView, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function rows() local out = {}; for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry then out[#out + 1] = r end end; return out end
local function wk(by, enemy, k) STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId(enemy, by), n = enemy, k = k, w = by, z = "Durotar" }), "GUILD", by .. "-Testrealm") end

B.Toggle()
local at
for i, key in ipairs(B.GUILD_KEYS) do if key == "war" then at = i end end
assert(at and B.GUILD_KEYS[at + 1] == "recruit" and B.subs.war and B.subs.war.text == L.TAB_WAR, "Guild > War, before Recruit")
local width = 2 * B.MARGIN
for i, key in ipairs(B.GUILD_KEYS) do width = width + B.subs[key]:GetWidth() + (i > 1 and 4 or 0) end
assert(width <= B.frame:GetWidth(), "the eleven sub-sections fit: " .. width)
B.ShowTab("war")
assert(B.tab == "war" and ns.char.guildSub == "war" and B.heading.text == L.HEAD_WAR and B.frame.empty.text == L.WAR_KILLERS_EMPTY, "empty at first")
assert(B.headText[2].text == L.WAR_COL_KILLS and B.headText[4].text == L.WAR_COL_SEEN_WHERE, "its own columns")
assert(WV.viewButton:IsShown() and WV.mineButton:IsShown() and WV.addButton:IsShown() and WV.addButton.text == L.WAR_ADD, "view, My list, Add killer")

-- the guild's killers: summed, with their victims and the note; where and when last seen
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true })
wk("Mario", "Malo Feo", 2)
War.Seen("Malo Feo", "Bosque")
STUB.Advance(1)
local r = rows()
assert(#r == 1 and r[1].name.text == "Malo Feo" and r[1].level.text == "3" and r[1].button.warEntry.kind == "killer", "the killer's row")
assert(r[1].zone.text:find("<Los Rojos>", 1, true) and r[1].zone.text:find(string.format(L.WAR_BY, "Mario, Tester"), 1, true) and r[1].zone.text:find("campea el cruce", 1, true), "guild, victims, note: " .. r[1].zone.text)
assert(r[1].group.text == "Bosque" and r[1].xph.text == L.J_DUR_LT, "where and when last seen")
-- the search
B.search = "nadie"; B.Refresh()
assert(#rows() == 0 and B.frame.empty.text == L.EMPTY_FILTERED, "a search that finds nothing")
B.search = "rojos"; B.Refresh()
assert(#rows() == 1, "a search by guild")
B.search = ""; B.Refresh()

-- My list
WV.mineButton.scripts.OnClick(WV.mineButton)
assert(WV.mine and B.frame.empty.text == L.WAR_MINE_EMPTY and WV.mineButton.text == L.WAR_GUILD_LIST and B.headText[4].text == "", "my list, empty")
War.AddPersonal("Pesado", { nt = "me ganquea" })
STUB.Advance(1)
r = rows()
assert(#r == 1 and r[1].name.text == "Pesado" and r[1].level.text == "1" and r[1].zone.text == "me ganquea" and r[1].button.warEntry.kind == "personal", "my list's row")
WV.mineButton.scripts.OnClick(WV.mineButton)
assert(not WV.mine and #rows() == 1 and rows()[1].name.text == "Malo Feo", "back to the guild's")

-- guilds at war: a member sees them, no Declare; an officer declares
WV.viewButton.scripts.OnClick(WV.viewButton)
STUB.MenuEntry(L.WAR_VIEW_GUILDS).cb()
assert(WV.view == "guilds" and B.frame.empty.text == L.WAR_GUILDS_EMPTY and B.headText[1].text == L.WAR_COL_GUILD, "the guilds view")
assert(not WV.mineButton:IsShown() and not WV.addButton:IsShown() and WV.viewButton.text == string.format(L.BTN_VIEW_FMT, L.WAR_VIEW_GUILDS), "a member: no Declare, no My list")
STUB.Receive("LVLM2", C.Encode("wg", STUB.Rec{ id = ns.NameKey("Los Rojos"), n = "Los Rojos", nt = "nos atacan" }), "GUILD", "Luis-Testrealm")
STUB.Advance(1)
r = rows()
assert(#r == 1 and r[1].name.text == "Los Rojos" and r[1].zone.text == "nos atacan" and r[1].group.text == "Luis" and r[1].button.warEntry.kind == "guild", "the guild at war's row")
STUB.iAmOfficer = true; B.Refresh()
assert(WV.addButton:IsShown() and WV.addButton.text == L.WAR_DECLARE, "an officer: Declare war")
STUB.iAmOfficer = false
WV.view = "killers"; B.Refresh()

-- more than a page: the pager
for i = 1, 21 do wk("Ana", "Enemigo " .. i, 1) end
STUB.Advance(1)
assert(#rows() == B.ROWS and B.journalNext:IsShown() and B.journalPageText.text == string.format(L.J_PAGE, 1, 2), "two pages")
B.TurnPage(1)
assert(#rows() == 2, "the rest on page two")
-- every other tab still draws
for _, k in ipairs(B.CONTENT_KEYS) do B.ShowTab(k) end
assert(not WV.viewButton:IsShown(), "the war buttons only on the war tab")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_view.test.lua
```

Falla con:

```
LUA ERROR in tests/war_view.test.lua: tests/war_view.test.lua:14: Guild > War, before Recruit
```

- [ ] **Paso 3: Implementa**


En `LevelMates/Board.lua` (línea 23), busca:

```lua
B.ACOLS = { 110, 1, 243, 151, 95 }
```

y sustitúyelo por:

```lua
B.ACOLS = { 110, 1, 243, 151, 95 }
B.WARCOLS = { 150, 40, 260, 80, 70 }   -- war: name, kills, guild · victims · note, where seen, when (same total as B.COLS)
```

En `LevelMates/Board.lua` (línea 32), busca:

```lua
B.GUILD_KEYS = { "announcements", "feed", "goals", "wishes", "crafts", "class", "members", "bank", "loot", "recruit" }
```

y sustitúyelo por:

```lua
B.GUILD_KEYS = { "announcements", "feed", "goals", "wishes", "crafts", "class", "members", "bank", "loot", "war", "recruit" }
```

En `LevelMates/Board.lua` (línea 33), busca:

```lua
B.CONTENT_KEYS = { "home", "mates", "lfg", "journal", "announcements", "feed", "goals", "wishes", "crafts", "class", "members", "bank", "loot", "recruit" }
```

y sustitúyelo por:

```lua
B.CONTENT_KEYS = { "home", "mates", "lfg", "journal", "announcements", "feed", "goals", "wishes", "crafts", "class", "members", "bank", "loot", "war", "recruit" }
```

En `LevelMates/Board.lua` (final de `TAB_LABELS`, línea 34), busca:

```lua
recruit = "TAB_RECRUIT", members = "TAB_MEMBERS", bank = "TAB_BANK", loot = "TAB_LOOT" }
```

y sustitúyelo por:

```lua
recruit = "TAB_RECRUIT", members = "TAB_MEMBERS", bank = "TAB_BANK", loot = "TAB_LOOT", war = "TAB_WAR" }
```

En `LevelMates/Board.lua` (final de `HEAD_KEY`, línea 36), busca:

```lua
recruit = "RECRUIT", members = "MEMBERS", bank = "BANK", loot = "LOOT" }
```

y sustitúyelo por:

```lua
recruit = "RECRUIT", members = "MEMBERS", bank = "BANK", loot = "LOOT", war = "WAR" }
```

En `LevelMates/Board.lua` (comentario de la línea 499), busca:

```lua
-- nine of them on one line
```

y sustitúyelo por:

```lua
-- eleven of them on one line
```

En `LevelMates/Board.lua` (línea 667, en `Build()`), busca:

```lua
	B.feedAnnouncements = announcements
```

y sustitúyelo por:

```lua
	B.feedAnnouncements = announcements
	ns.WarView.Build(f)   -- Guild > War: its view, "My list" and add / declare buttons
```

En `LevelMates/Board.lua` (`SetHeaders()`, líneas 1028-1031), busca:

```lua
		for i, text in ipairs({ L.COL_NAME, "", L.TAB_ANNOUNCEMENTS, L.ANNOUNCEMENTS_VISIBILITY, L.ANNOUNCEMENTS_DATE }) do B.headText[i]:SetText(text) end
		return
	end
```

y sustitúyelo por:

```lua
		for i, text in ipairs({ L.COL_NAME, "", L.TAB_ANNOUNCEMENTS, L.ANNOUNCEMENTS_VISIBILITY, L.ANNOUNCEMENTS_DATE }) do B.headText[i]:SetText(text) end
		return
	end
	if B.tab == "war" then
		for i, text in ipairs(ns.WarView.Headers()) do B.headText[i]:SetText(text); B.headText[i]:SetTextColor(1, 0.82, 0) end
		return
	end
```

En `LevelMates/Board.lua` (final de `RowBg`, líneas 1140-1142), busca:

```lua
	else r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.06 or 0) end
end
```

y sustitúyelo por:

```lua
	else r.bg:SetColorTexture(1, 1, 1, i % 2 == 0 and 0.06 or 0) end
end
B.ClearRow, B.RowBg, B.SetClassIcon, B.ClassColor = ClearRow, RowBg, SetClassIcon, ClassColor   -- for views kept in their own files (WarView)
```

En `LevelMates/Board.lua` (final de `PAGE_KEY`, línea 2455), busca:

```lua
members = "memberPage", bank = "bankPage", loot = "lootPage" }
```

y sustitúyelo por:

```lua
members = "memberPage", bank = "bankPage", loot = "lootPage", war = "warPage" }
```

En `LevelMates/Board.lua` (final de `RefreshTabs()`, líneas 2603-2604), busca:

```lua
	B.recruitDaysButton:SetText(string.format(L.INACTIVE_DAYS, ns.char.inactiveDays or 14))
end
```

y sustitúyelo por:

```lua
	B.recruitDaysButton:SetText(string.format(L.INACTIVE_DAYS, ns.char.inactiveDays or 14))
	ns.WarView.RefreshButtons(B.tab == "war")
end
```

En `LevelMates/Board.lua` (`B.Refresh()`, líneas 2626-2627), busca:

```lua
		list, pages = Page(ns.GuildAnnouncements.List(B.search))
```

y sustitúyelo por:

```lua
		list, pages = Page(ns.GuildAnnouncements.List(B.search))
	elseif B.tab == "war" then
		list, pages = Page(ns.WarView.Visible(B.search))
```

En `LevelMates/Board.lua` (`SetColumns(...)` de `B.Refresh()`, línea 2656), busca:

```lua
B.tab == "announcements" and B.ACOLS or feed and B.FCOLS
```

y sustitúyelo por:

```lua
B.tab == "announcements" and B.ACOLS or B.tab == "war" and B.WARCOLS or feed and B.FCOLS
```

En `LevelMates/Board.lua` (principio de la línea 2716 (el reparto de `Fill*`)), busca:

```lua
	elseif feed then FillFeed(list) elseif crafts then FillCrafts(list)
```

y sustitúyelo por:

```lua
	elseif B.tab == "war" then ns.WarView.Fill(B.rows, list)
	elseif feed then FillFeed(list) elseif crafts then FillCrafts(list)
```

En `LevelMates/Board.lua` (texto de lista vacía, línea 2739), busca:

```lua
		elseif B.tab == "announcements" then emptyText = L.ANNOUNCEMENTS_EMPTY
```

y sustitúyelo por:

```lua
		elseif B.tab == "announcements" then emptyText = L.ANNOUNCEMENTS_EMPTY
		elseif B.tab == "war" then emptyText = ns.WarView.EmptyText()
```

En `LevelMates/Board.lua` (el paginador, línea 2765), busca:

```lua
or B.tab == "members" or B.tab == "bank" or B.tab == "loot") and paged then
```

y sustitúyelo por:

```lua
or B.tab == "members" or B.tab == "bank" or B.tab == "loot" or B.tab == "war") and paged then
```

En `LevelMates/Board.lua` (las filas de ayuda, línea 2768), busca:

```lua
	if journal or goals or wishes or crafts or feed or recruit or class or home or B.tab == "members" or B.tab == "bank" or B.tab == "loot" then
```

y sustitúyelo por:

```lua
	if journal or goals or wishes or crafts or feed or recruit or class or home or B.tab == "members" or B.tab == "bank" or B.tab == "loot" or B.tab == "war" then
```

Crea `LevelMates/WarView.lua` con este contenido completo:

```lua
-- WarView.lua: Guild > War (spec 2026-12-01-levelmates-war-list-design, decision 10). Two views: the guild's killers
-- (with "My list" for my own) and the guilds at war. Board.lua draws the rows through WV.Visible, WV.Headers, WV.Fill
-- and WV.EmptyText, builds WV's buttons (WV.Build) and shows them from its RefreshTabs (WV.RefreshButtons).
local _, ns = ...
local WV = {}
ns.WarView = WV
local L, War = ns.L, ns.War
WV.view, WV.mine = "killers", false   -- "killers" | "guilds"; my own list in place of the guild's killers
WV.SKULL_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_8"
WV.GUILD_ICON = "Interface\\Icons\\Ability_DualWield"

local function found(q, ...)
	if q == "" then return true end
	for i = 1, select("#", ...) do
		local v = select(i, ...)
		if type(v) == "string" and v:lower():find(q, 1, true) then return true end
	end
	return false
end
-- The current view's rows, searched: { kind = "killer" | "personal" | "guild", e = the list's entry }.
function WV.Visible(search)
	local q, out = (search or ""):lower(), {}
	if WV.view == "guilds" then
		for _, g in ipairs(War.Guilds()) do if found(q, g.n, g.nt, g.by) then out[#out + 1] = { kind = "guild", e = g } end end
	elseif WV.mine then
		for _, p in ipairs(War.Personal()) do if found(q, p.n, p.g, p.nt) then out[#out + 1] = { kind = "personal", e = p } end end
	else
		for _, k in ipairs(War.Killers()) do if found(q, k.n, k.g, k.nt, War.Victims(k)) then out[#out + 1] = { kind = "killer", e = k } end end
	end
	return out
end
function WV.Headers()
	if WV.view == "guilds" then return { L.WAR_COL_GUILD, "", L.COL_NOTE, L.WAR_COL_BY, L.WAR_COL_SINCE } end
	if WV.mine then return { L.COL_NAME, L.WAR_COL_KILLS, L.WAR_COL_DETAILS, "", L.WAR_COL_SINCE } end
	return { L.COL_NAME, L.WAR_COL_KILLS, L.WAR_COL_DETAILS, L.WAR_COL_SEEN_WHERE, L.WAR_COL_SEEN }
end
function WV.EmptyText()
	if (ns.Board.search or "") ~= "" then return L.EMPTY_FILTERED end
	if WV.view == "guilds" then return L.WAR_GUILDS_EMPTY end
	return WV.mine and L.WAR_MINE_EMPTY or L.WAR_KILLERS_EMPTY
end

local function joined(...)   -- the parts that say something, " · " between them
	local out = {}
	for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "string" and v ~= "" then out[#out + 1] = v end end
	return table.concat(out, " · ")
end
local function guildTag(g) return g and ("<" .. g .. ">") or nil end
local function setIcon(r, tex, trim)
	r.icon:SetTexture(tex)
	if trim then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else r.icon:SetTexCoord(0, 1, 0, 1) end
	r.icon:SetDesaturated(false); r.icon:Show()
end
-- The page's rows, on Board's row widgets (icon, name, level, zone, group, xph).
function WV.Fill(rows, list)
	local B = ns.Board
	for i, r in ipairs(rows) do
		B.ClearRow(r)
		local item = list[i]
		r.button.warEntry = item
		if item then
			local e = item.e
			for _, col in ipairs({ r.name, r.level, r.zone, r.group, r.xph }) do col:SetTextColor(ns.Skin.Ink(1, 1, 1)) end
			if item.kind == "guild" then
				setIcon(r, WV.GUILD_ICON, true)
				r.name:SetText(e.n); r.name:SetTextColor(1, 0.35, 0.3)
				r.zone:SetText(e.nt or "")
				r.group:SetText(e.by or "")
				r.xph:SetText(date("%d/%m/%Y", e.v))
			else
				if e.c then B.SetClassIcon(r.icon, e.c); r.icon:SetDesaturated(false) else setIcon(r, WV.SKULL_ICON, false) end
				r.name:SetText(e.n)
				if e.c then r.name:SetTextColor(B.ClassColor(e.c)) end
				r.level:SetText(string.format("%d", e.k)); r.level:SetTextColor(1, 0.35, 0.3)
				if item.kind == "killer" then
					r.zone:SetText(joined(guildTag(e.g), string.format(L.WAR_BY, War.Victims(e)), e.nt))
					local at, zone = War.LastSeen(e.n)
					r.group:SetText(zone or e.z or "")
					r.xph:SetText(at and ns.Journal.Short(math.max(0, time() - at)) or date("%d/%m", e.v))
				else
					r.zone:SetText(joined(guildTag(e.g), e.nt))
					r.xph:SetText(e.at and date("%d/%m/%Y", e.at) or "")
				end
			end
			r.button:Show(); B.RowBg(r, i, false)
		end
	end
end

-- The tab's buttons, on the book's bottom strip: the view (right), "My list" (left of it), add / declare (left).
function WV.Build(f)
	local W = ns.Widgets
	local view = ns.Skin.Button(f)
	view:SetSize(170, 20); view:SetPoint("BOTTOMRIGHT", -12, 3)
	view:SetScript("OnClick", function(self)
		W.PickMenu(self, L.BTN_VIEW_TITLE, { { value = "killers", label = L.WAR_VIEW_KILLERS }, { value = "guilds", label = L.WAR_VIEW_GUILDS } }, WV.view,
			function(v) WV.view = v; ns.Board.warPage = 1; ns.Board.Refresh() end)
	end)
	local mine = ns.Skin.Button(f)
	mine:SetSize(130, 20); mine:SetPoint("RIGHT", view, "LEFT", -6, 0)
	mine:SetScript("OnClick", function() WV.mine = not WV.mine; ns.Board.warPage = 1; ns.Board.Refresh() end)
	local add = ns.Skin.Button(f)
	add:SetSize(140, 20); add:SetPoint("BOTTOMLEFT", 12, 3)
	add:SetScript("OnClick", function() if WV.view == "guilds" then WV.AskDeclare() else WV.AskAdd() end end)
	view:Hide(); mine:Hide(); add:Hide()
	WV.viewButton, WV.mineButton, WV.addButton = view, mine, add
end
function WV.RefreshButtons(shown)
	if not WV.viewButton then return end
	local guilds = WV.view == "guilds"
	WV.viewButton:SetShown(shown)
	WV.viewButton:SetText(string.format(L.BTN_VIEW_FMT, guilds and L.WAR_VIEW_GUILDS or L.WAR_VIEW_KILLERS))
	WV.mineButton:SetShown(shown and not guilds)
	WV.mineButton:SetText(WV.mine and L.WAR_GUILD_LIST or L.WAR_MY_LIST)
	WV.addButton:SetShown(shown and (not guilds or War.CanDeclare()))
	WV.addButton:SetText(guilds and L.WAR_DECLARE or L.WAR_ADD)
end

-- A change in the lists (or a sighting) redraws the tab while it is open, once per half second at most.
ns.OnRedraw("war", function() local B = ns.Board; return B.frame ~= nil and B.frame:IsShown() and B.tab == "war" end, function() ns.Board.Refresh() end)
ns.On("LM_WAR_CHANGED", function() ns.Dirty("war") end)
```

En `LevelMates/LevelMates.toc` (tras `WarDeath.lua`), busca:

```
WarDeath.lua
```

y sustitúyelo por:

```
WarDeath.lua
WarView.lua
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_view.test.lua
```

Salida: `ok tests/war_view.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/guild_ui.test.lua
node tools/run-lua-test.mjs LevelMates tests/board_width.test.lua
node tools/run-lua-test.mjs LevelMates tests/board_class.test.lua
node tools/run-lua-test.mjs LevelMates tests/board_tabs.test.lua
node tools/run-lua-test.mjs LevelMates tests/board_heads.test.lua
node tools/run-lua-test.mjs LevelMates tests/guild_announcements.test.lua
node tools/run-lua-test.mjs LevelMates tests/board.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: La suite completa sigue pasando**

```bash
npm test
```

Todo `ok …` y, al final, `ok policy`; código de salida 0 (unos 15 minutos).

- [ ] **Paso 7: Commit**

```bash
git add LevelMates/Board.lua LevelMates/WarView.lua LevelMates/LevelMates.toc tests/war_view.test.lua
git commit -m "feat(war): Guild > War tab with killers, my list and guilds at war"
```

### Tarea 11: La pestaña a mano: menú de fila, tooltip, «Apuntar asesino» y «Declarar guerra»

**Files:**
- Modify: `LevelMates/Board.lua` (clic de fila, línea 276; tooltip, línea 362)
- Modify: `LevelMates/WarView.lua` (bloque nuevo antes de «-- A change in the lists»)
- Create: `tests/war_view_actions.test.lua`

Todo lo que cambia una lista sale de un clic (menú contextual o botón de un diálogo). Los diálogos son `StaticPopupDialogs` como `Ask.lua`/`Help.lua`: `button1` → `OnAccept`, `button3` → `OnAlt`, `button2` cierra. El stub guarda el último en `STUB.lastPopup`/`STUB.lastDialog` (con su `EditBox`) y el último menú en `STUB.lastMenu` (`STUB.MenuEntry(texto).cb()` lo pulsa). Las líneas de `Board.lua` citadas son las del original (la tarea 10 las desplazó unas pocas): busca el texto citado.

**Interfaz.** Produce: `WV.Tooltip(owner, item)`, `WV.Click(item, owner)`, `WV.SplitNote(text)` → `name, note` (crudos), `WV.Target()` → `{ n, c, g }` o `nil`, `WV.AskAdd()`, `WV.AskDeclare()`; diálogos `LEVELMATES_WAR_ADD` y `LEVELMATES_WAR_DECLARE`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_view_actions.test.lua`:

```lua
-- Guild > War, by hand: a row's tooltip and menu (add to my list or the guild's, remove what is mine, officers remove
-- anyone's and end wars), "Add killer" (my target written in) and "Declare war" (officers)
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, WV, C, L = ns.Board, ns.War, ns.WarView, ns.Comm, ns.L
STUB.guildRoles = { Luis = 2 }; ns.Roster.InvalidateGuildRoster()
local function row(name) for _, r in ipairs(B.rows) do if r.button:IsShown() and r.button.warEntry and r.name.text == name then return r end end end
local function click(name) local r = row(name); r.button.scripts.OnClick(r.button, "LeftButton") end
War.AddKiller("Malo Feo", { c = "ROGUE", g = "Los Rojos", nt = "campea el cruce", kill = true })
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Malo Feo", "Mario"), n = "Malo Feo", k = 2, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
STUB.Receive("LVLM2", C.Encode("wk", STUB.Rec{ id = War.KillerId("Solo De Mario", "Mario"), n = "Solo De Mario", k = 1, w = "Mario", z = "Durotar" }), "GUILD", "Mario-Testrealm")
B.ShowTab("war")

-- the tooltip: each victim, the guild, the note
local r = row("Malo Feo")
r.button.scripts.OnEnter(r.button)
local tip = table.concat(GameTooltip.lines, "\n")
assert(tip:find("Mario: 2", 1, true) and tip:find("Tester: 1", 1, true) and tip:find("<Los Rojos>", 1, true) and tip:find("campea el cruce", 1, true), "the tooltip: " .. tip)
-- the menu: to my list; remove only what is mine, unless an officer
click("Malo Feo")
assert(STUB.lastMenu.title == "Malo Feo" and STUB.MenuEntry(L.WAR_MENU_TO_MINE) and STUB.MenuEntry(L.WAR_MENU_REMOVE), "mine: add to my list, remove")
STUB.MenuEntry(L.WAR_MENU_TO_MINE).cb()
assert(War.Find("Malo Feo").personal and War.Find("Malo Feo").personal.g == "Los Rojos", "copied to my list")
click("Solo De Mario")
assert(STUB.MenuEntry(L.WAR_MENU_TO_MINE) and not STUB.MenuEntry(L.WAR_MENU_REMOVE), "someone else's: no remove")
STUB.iAmOfficer = true
click("Solo De Mario")
STUB.MenuEntry(L.WAR_MENU_REMOVE).cb()
STUB.iAmOfficer = false
STUB.Advance(1)
assert(not War.Find("Solo De Mario") and not row("Solo De Mario"), "an officer removes anyone's")
click("Malo Feo")
STUB.MenuEntry(L.WAR_MENU_REMOVE).cb()
STUB.Advance(1)
assert(War.Find("Malo Feo").killer.k == 2 and not War.Find("Malo Feo").killer.mine, "mine removed, Mario's stays")

-- my list's menu: to the guild's list (with my deaths), remove
WV.mineButton.scripts.OnClick(WV.mineButton)
War.AddPersonal("Pesado", { nt = "me ganquea", kill = true }); War.AddPersonal("Pesado", { kill = true })
STUB.Advance(1)
click("Pesado")
STUB.MenuEntry(L.WAR_MENU_TO_GUILD).cb()
local m = War.Find("Pesado")
assert(m.killer and m.killer.k == 2 and m.killer.nt == "me ganquea", "to the guild's list with my deaths and note")
click("Pesado")
STUB.MenuEntry(L.WAR_MENU_REMOVE_MINE).cb()
assert(not War.Find("Pesado").personal and War.Find("Pesado").killer, "off my list, still on the guild's")
WV.mineButton.scripts.OnClick(WV.mineButton)

-- "Add killer": my target written in, to the guild's list (third button) or mine (first)
STUB.units.target = { name = "Otro", surname = "Tipo", player = true, classFile = "MAGE", guild = "Los Azules" }
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastPopup == "LEVELMATES_WAR_ADD" and STUB.lastDialog.EditBox:GetText() == "Otro Tipo", "my target written in")
STUB.lastDialog.EditBox:SetText("Otro Tipo, mago de hielo")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAlt(STUB.lastDialog)
m = War.Find("Otro Tipo")
assert(m.killer and m.killer.nt == "mago de hielo" and m.killer.c == "MAGE" and m.killer.g == "Los Azules", "to the guild's list, with class and guild")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAccept(STUB.lastDialog)
assert(War.Find("Otro Tipo").personal, "and to mine")
STUB.units.target = nil
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastDialog.EditBox:GetText() == nil, "no target, nothing written in")
STUB.lastDialog.EditBox:SetText("Mario, broma")
StaticPopupDialogs.LEVELMATES_WAR_ADD.OnAccept(STUB.lastDialog)
assert(not War.Find("Mario"), "a guildmate is refused")

-- "Declare war" and the guild's menu: officers only
WV.view = "guilds"; B.Refresh()
WV.AskDeclare()
assert(STUB.lastPopup ~= "LEVELMATES_WAR_DECLARE", "a member cannot")
STUB.iAmOfficer = true; B.Refresh()
WV.addButton.scripts.OnClick(WV.addButton)
assert(STUB.lastPopup == "LEVELMATES_WAR_DECLARE", "an officer gets the box")
STUB.lastDialog.EditBox:SetText("Los Rojos, nos atacan en el cruce")
StaticPopupDialogs.LEVELMATES_WAR_DECLARE.OnAccept(STUB.lastDialog)
STUB.Advance(1)
r = row("Los Rojos")
assert(r and r.zone.text == "nos atacan en el cruce" and r.group.text == "Tester", "declared")
click("Los Rojos")
STUB.MenuEntry(L.WAR_MENU_RETIRE).cb()
assert(#War.Guilds() == 0, "an officer ends it")
STUB.iAmOfficer = false
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_view_actions.test.lua
```

Falla con:

```
LUA ERROR in tests/war_view_actions.test.lua: tests/war_view_actions.test.lua:19: the tooltip:
```

- [ ] **Paso 3: Implementa**


En `LevelMates/Board.lua` (`OnClick` de las filas, línea 276), busca:

```lua
			if B.tab == "feed" then return end
```

y sustitúyelo por:

```lua
			if B.tab == "war" then
				if self.warEntry then ns.WarView.Click(self.warEntry, self) end
				return
			end
			if B.tab == "feed" then return end
```

En `LevelMates/Board.lua` (`OnEnter` de las filas, línea 362), busca:

```lua
			elseif B.tab == "mates" and self.mate then   -- partner match and shared rested XP
```

y sustitúyelo por:

```lua
			elseif B.tab == "war" and self.warEntry then   -- war: each victim's deaths, the guild, the whole note
				ns.WarView.Tooltip(self, self.warEntry)
			elseif B.tab == "mates" and self.mate then   -- partner match and shared rested XP
```

En `LevelMates/WarView.lua` (antes del bloque «-- A change in the lists…»), busca:

```lua
-- A change in the lists (or a sighting) redraws
```

y sustitúyelo por:

```lua
-- A row's tooltip: each victim's deaths, the guild, the whole note.
function WV.Tooltip(owner, item)
	local e = item.e
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:AddLine(e.n, 1, 0.82, 0)
	for _, b in ipairs(item.kind == "killer" and e.by or {}) do GameTooltip:AddLine(string.format(L.WAR_TT_VICTIM, b.name, b.k), 1, 1, 1) end
	if e.g then GameTooltip:AddLine(guildTag(e.g), 0.8, 0.8, 0.8) end
	if e.nt then GameTooltip:AddLine(e.nt, 1, 1, 1, true) end
	GameTooltip:Show()
end

-- A row's click: what can be done with it (each entry from a click).
function WV.Click(item, owner)
	local e = item.e
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(e.n)
		if item.kind == "killer" then
			root:CreateButton(L.WAR_MENU_TO_MINE, function() if War.AddPersonal(e.n, { c = e.c, g = e.g, nt = e.nt }) then ns.Say(L.WAR_ADDED_MINE, e.n) end end)
			if War.MayRemove(e) then root:CreateButton(L.WAR_MENU_REMOVE, function() ns.Say(L.WAR_REMOVED, e.n, War.RemoveKiller(e.n)) end) end
		elseif item.kind == "personal" then
			root:CreateButton(L.WAR_MENU_TO_GUILD, function() if War.AddKiller(e.n, { c = e.c, g = e.g, nt = e.nt, k = e.k }) then ns.Say(L.WAR_ADDED_GUILD, e.n) end end)
			root:CreateButton(L.WAR_MENU_REMOVE_MINE, function() if War.RemovePersonal(e.n) then ns.Say(L.WAR_REMOVED_MINE, e.n) end end)
		elseif War.CanDeclare() then
			root:CreateButton(L.WAR_MENU_RETIRE, function() if War.Retire(e.n) then ns.Say(L.WAR_RETIRED, e.n) end end)
		end
	end)
end

-- "Name, note": the text before the first comma, and what follows it (raw: each caller cleans its own way).
function WV.SplitNote(text)
	text = tostring(text or "")
	local name, note = text:match("^([^,]*),(.*)$")
	return name or text, note
end
local function boxText(dialog)
	local eb = dialog and (dialog.GetEditBox and dialog:GetEditBox() or dialog.EditBox)
	return eb and eb:GetText() or ""
end
-- My target, when it is a player who could be an enemy: { n, c, g }, or nil.
function WV.Target()
	if not War.UnitIsPlayer("target") then return nil end
	local name = War.UnitName("target")
	if not name or ns.Same(name, ns.Me()) or ns.Roster.IsGuildmate(name) then return nil end
	return { n = name, c = War.UnitClass("target"), g = War.UnitGuild("target") }
end

-- "Add killer": a name and a note, to my list (first button) or the guild's (third), my target written in already
-- (its class and guild come along while the name is still its name).
local function addFromBox(dialog, guild)
	local raw, note = WV.SplitNote(boxText(dialog))
	local name, info, t = War.CleanName(raw), { nt = note }, WV.addTarget
	if t and name == t.n then info.c, info.g = t.c, t.g end
	if guild then
		if War.AddKiller(name, info) then ns.Say(L.WAR_ADDED_GUILD, name) end
	elseif War.AddPersonal(name, info) then ns.Say(L.WAR_ADDED_MINE, name) end
end
function WV.AskAdd()
	StaticPopupDialogs.LEVELMATES_WAR_ADD = StaticPopupDialogs.LEVELMATES_WAR_ADD or {
		text = L.WAR_ADD_PROMPT, button1 = L.WAR_TO_MINE, button2 = CANCEL, button3 = L.WAR_TO_GUILD,
		hasEditBox = true, maxLetters = War.NAME + War.NOTE + 2, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) addFromBox(self, false) end,
		OnAlt = function(self) addFromBox(self, true) end,
	}
	WV.addTarget = WV.Target()
	local dialog = StaticPopup_Show("LEVELMATES_WAR_ADD")
	local eb = dialog and (dialog.GetEditBox and dialog:GetEditBox() or dialog.EditBox)
	if eb and WV.addTarget then eb:SetText(WV.addTarget.n) end
end

-- "Declare war" (officers): a guild and a note.
function WV.AskDeclare()
	if not War.CanDeclare() then ns.Say(L.WAR_NOT_OFFICER); return end
	StaticPopupDialogs.LEVELMATES_WAR_DECLARE = StaticPopupDialogs.LEVELMATES_WAR_DECLARE or {
		text = L.WAR_DECLARE_PROMPT, button1 = L.WAR_DECLARE, button2 = CANCEL,
		hasEditBox = true, maxLetters = War.NAME + War.NOTE + 2, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self)
			local name, note = WV.SplitNote(boxText(self))
			if War.Declare(name, note) then ns.Say(L.WAR_DECLARED, War.Clean(name, War.NAME)) end
		end,
	}
	StaticPopup_Show("LEVELMATES_WAR_DECLARE")
end

-- A change in the lists (or a sighting) redraws
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_view_actions.test.lua
```

Salida: `ok tests/war_view_actions.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_view.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/Board.lua LevelMates/WarView.lua tests/war_view_actions.test.lua
git commit -m "feat(war): row menus, tooltip, add a killer by hand and declare war"
```

### Tarea 12: El diálogo de muerte: «Te ha matado X. ¿Dónde lo apuntas?»

**Files:**
- Modify: `LevelMates/WarView.lua` (bloque nuevo antes de «-- A change in the lists»)
- Create: `tests/war_death_ask.test.lua`

`WarDeath.lua` (tarea 9) solo lanza `ns.Fire("LM_WAR_KILLED_BY", { n, c, g })`; aquí se escucha y se pregunta. Así `WarDeath` no depende de la interfaz.

**Interfaz.** Produce: `WV.AskDeath(killer)` (diálogo `LEVELMATES_WAR_DEATH`), escuchando `LM_WAR_KILLED_BY`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_death_ask.test.lua`:

```lua
-- The question after a death to a player: "X killed you. Where do you add them?" My list, the guild's or No, with an
-- optional note; either list counts that death
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local War, L = ns.War, ns.L
local D = function() return StaticPopupDialogs.LEVELMATES_WAR_DEATH end
ns.Fire("LM_WAR_KILLED_BY", { n = "Asesino Nuevo", c = "MAGE", g = "Los Rojos" })
assert(STUB.lastPopup == "LEVELMATES_WAR_DEATH" and D().button1 == L.WAR_TO_MINE and D().button2 == L.WAR_NO and D().button3 == L.WAR_TO_GUILD and D().hasEditBox and D().whileDead, "asked, with a note box, while dead")
assert(STUB.lastDialog.data.n == "Asesino Nuevo", "the dialog knows whom")
STUB.lastDialog.EditBox:SetText("me pilló pescando")
D().OnAlt(STUB.lastDialog)
local m = War.Find("Asesino Nuevo")
assert(m and m.killer and m.killer.k == 1 and m.killer.nt == "me pilló pescando" and m.killer.c == "MAGE" and m.killer.g == "Los Rojos", "to the guild's list, one death")
ns.Fire("LM_WAR_KILLED_BY", { n = "Otro Asesino" })
D().OnAccept(STUB.lastDialog)
m = War.Find("Otro Asesino")
assert(m and m.personal and m.personal.k == 1 and not m.shared, "to my list, one death")
ns.Fire("LM_WAR_KILLED_BY", { n = "Otro Asesino" })
D().OnAccept(STUB.lastDialog)
assert(War.Find("Otro Asesino").personal.k == 2, "again: one more")
ns.Fire("LM_WAR_KILLED_BY", { n = "Nadie Importante" })
assert(not War.Find("Nadie Importante"), "No (or Esc): nothing")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_death_ask.test.lua
```

Falla con:

```
LUA ERROR in tests/war_death_ask.test.lua: tests/war_death_ask.test.lua:9: asked, with a note box, while dead
```

- [ ] **Paso 3: Implementa**


En `LevelMates/WarView.lua` (antes del bloque «-- A change in the lists…»), busca:

```lua
-- A change in the lists (or a sighting) redraws
```

y sustitúyelo por:

```lua
-- After a death to a player (WarDeath): "X killed you. Where do you add them?" My list, No, the guild's list, with an
-- optional note. Either list counts this death.
local function addFromDeath(dialog, guild)
	local k = dialog and dialog.data or WV.pendingDeath
	if not k then return end
	local info = { c = k.c, g = k.g, nt = boxText(dialog), kill = true }
	if guild then
		if War.AddKiller(k.n, info) then ns.Say(L.WAR_ADDED_GUILD, k.n) end
	elseif War.AddPersonal(k.n, info) then ns.Say(L.WAR_ADDED_MINE, k.n) end
end
function WV.AskDeath(killer)
	if type(killer) ~= "table" or not killer.n then return end
	StaticPopupDialogs.LEVELMATES_WAR_DEATH = StaticPopupDialogs.LEVELMATES_WAR_DEATH or {
		text = L.WAR_DEATH_ASK, button1 = L.WAR_TO_MINE, button2 = L.WAR_NO, button3 = L.WAR_TO_GUILD,
		hasEditBox = true, maxLetters = War.NOTE, timeout = 0, whileDead = true, hideOnEscape = true,
		OnAccept = function(self) addFromDeath(self, false) end,
		OnAlt = function(self) addFromDeath(self, true) end,
	}
	WV.pendingDeath = killer
	local dialog = StaticPopup_Show("LEVELMATES_WAR_DEATH", killer.n, nil, killer)
	if dialog then dialog.data = killer end
end
ns.On("LM_WAR_KILLED_BY", WV.AskDeath)

-- A change in the lists (or a sighting) redraws
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_death_ask.test.lua
```

Salida: `ok tests/war_death_ask.test.lua`.

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/WarView.lua tests/war_death_ask.test.lua
git commit -m "feat(war): ask where to add my killer after a death"
```

### Tarea 13: `/lm guerra` (y `/lm war`): abrir, apuntar y quitar

**Files:**
- Modify: `LevelMates/WarView.lua` (añadir al final)
- Create: `tests/war_slash.test.lua`

`ns.Slash(sub, fn)` (Core.lua:144) registra un subcomando; `SlashCmdList.LEVELMATES("guerra apuntar …")` llama a `fn("apuntar …")`. Mientras el libro está abierto, `ns.Say` escribe al pie del libro y no en el chat: la prueba lo cierra antes de mirar `STUB.printed`.

**Interfaz.** Produce: `WV.Slash(rest)`; `ns.Slash("guerra")` y `ns.Slash("war")`. Palabras: `apuntar`/`add`, `hermandad`/`guild`, `quitar`/`remove`.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_slash.test.lua`:

```lua
-- /lm guerra (and /lm war): the tab; apuntar [hermandad] [name][, note] with my target, a name or my last killer;
-- quitar <name>; anything else, the usage line
STUB.Fire("ADDON_LOADED", "LevelMates")
local _, ns = ...
STUB.Fire("PLAYER_ENTERING_WORLD", true, false); STUB.Advance(30)
local B, War, L = ns.Board, ns.War, ns.L
local function said(from, text) for i = from + 1, #STUB.printed do if STUB.printed[i]:find(text, 1, true) then return STUB.printed[i] end end end
local lm = SlashCmdList.LEVELMATES
lm("guerra")
assert(B.frame:IsShown() and B.tab == "war", "the tab")
B.frame:Hide()   -- what a command says goes to chat while the book is closed
lm("war")
assert(B.frame:IsShown() and B.tab == "war", "in English too")
B.frame:Hide()
-- my target, to my list
STUB.units.target = { name = "Objetivo", surname = "Malo", player = true, classFile = "HUNTER", guild = "Los Rojos" }
local p = #STUB.printed
lm("guerra apuntar")
local m = War.Find("Objetivo Malo")
assert(m and m.personal and m.personal.c == "HUNTER" and m.personal.g == "Los Rojos" and not m.shared, "my target, to my list")
assert(said(p, string.format(L.WAR_ADDED_MINE, "Objetivo Malo")), "said")
-- a name and a note, to the guild's list; an empty name: my target
lm("guerra apuntar hermandad Tercero, ladrón de menas")
assert(War.Find("Tercero").killer and War.Find("Tercero").killer.nt == "ladrón de menas", "a name and a note to the guild's")
lm("war add guild , campea")
assert(War.Find("Objetivo Malo").killer and War.Find("Objetivo Malo").killer.nt == "campea" and War.Find("Objetivo Malo").killer.c == "HUNTER", "no name: my target, to the guild's")
-- no target: my last killer; nothing at all: the usage line
STUB.units.target = nil
ns.WarDeath.last = { n = "Ultimo Asesino" }
lm("guerra apuntar")
assert(War.Find("Ultimo Asesino") and War.Find("Ultimo Asesino").personal, "my last killer")
ns.WarDeath.last = nil
p = #STUB.printed
lm("guerra apuntar")
assert(said(p, L.WAR_CMD_USAGE), "nothing to add: the usage")
-- quitar
p = #STUB.printed
lm("guerra quitar Tercero")
assert(not War.Find("Tercero") and said(p, string.format(L.WAR_REMOVED, "Tercero", 1)), "removed")
lm("guerra quitar objetivo malo")
assert(not War.Find("Objetivo Malo"), "from both lists, any case")
p = #STUB.printed
lm("guerra quitar Nadie")
assert(said(p, string.format(L.WAR_NOT_FOUND, "Nadie")), "not on the lists")
p = #STUB.printed
lm("guerra bailar")
assert(said(p, L.WAR_CMD_USAGE), "anything else: the usage")
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_slash.test.lua
```

Falla con:

```
LUA ERROR in tests/war_slash.test.lua: tests/war_slash.test.lua:10: attempt to index a nil value (field 'frame')
```

- [ ] **Paso 3: Implementa**


Añade al final de `LevelMates/WarView.lua`:

```lua
-- /lm guerra: the tab; /lm guerra apuntar [hermandad] [name][, note]: that name, else my target, else my last killer,
-- to my list (to the guild's with "hermandad"); /lm guerra quitar <name>. English: /lm war, add [guild], remove.
function WV.Slash(rest)
	local verb, args = strtrim(rest or ""):match("^(%S*)%s*(.-)$")
	verb = (verb or ""):lower()
	if verb == "" then ns.Board.ShowTab("war"); return end
	if verb == "apuntar" or verb == "add" then
		local first, more = args:match("^(%S+)%s*(.-)$")
		local guild = first ~= nil and (first:lower() == "hermandad" or first:lower() == "guild")
		if guild then args = more end
		local raw, note = WV.SplitNote(args)
		local info = { nt = note }
		local name = War.CleanName(raw)
		if not name then
			local t = WV.Target()
			if t then name, info.c, info.g = t.n, t.c, t.g else name = ns.WarDeath.Last() end
		end
		if not name then ns.Say(L.WAR_CMD_USAGE); return end
		if guild then
			if War.AddKiller(name, info) then ns.Say(L.WAR_ADDED_GUILD, name) end
		elseif War.AddPersonal(name, info) then ns.Say(L.WAR_ADDED_MINE, name) end
		return
	end
	if verb == "quitar" or verb == "remove" then
		local name = War.CleanName(args)
		if not name then ns.Say(L.WAR_CMD_USAGE); return end
		local mine = War.RemovePersonal(name)
		local n = War.RemoveKiller(name) + (mine and 1 or 0)
		if n > 0 then ns.Say(L.WAR_REMOVED, name, n) else ns.Say(L.WAR_NOT_FOUND, name) end
		return
	end
	ns.Say(L.WAR_CMD_USAGE)
end
ns.Slash("guerra", WV.Slash); ns.Slash("war", WV.Slash)
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_slash.test.lua
```

Salida: `ok tests/war_slash.test.lua`.

- [ ] **Paso 5: Commit**

```bash
git add LevelMates/WarView.lua tests/war_slash.test.lua
git commit -m "feat(war): /lm guerra to open, add and remove"
```

### Tarea 14: Opciones → Avisos → Lista de guerra

**Files:**
- Modify: `LevelMates/Settings.lua:187-188` (página de avisos) y `:191` (`S.QUIET_KEYS`)
- Create: `tests/war_settings.test.lua`

`Bool(category, key, name, tooltip, onChange)` registra un interruptor sobre `ns.db.settings[key]` con el valor de `ns.DEFAULTS[key]` (tarea 3). El modo tranquilo apaga los avisos menores: solo se le añade `warSightScreen`; los avisos propios de guerra se quedan, como la ayuda (el sonido sí calla, porque `warSound` exige también el interruptor general `sound`).

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_settings.test.lua`:

```lua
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
```

- [ ] **Paso 2: Ejecútala y mira cómo falla**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_settings.test.lua
```

Falla con:

```
LUA ERROR in tests/war_settings.test.lua: tests/war_settings.test.lua:12: a War list header on Notices
```

- [ ] **Paso 3: Implementa**


En `LevelMates/Settings.lua` (líneas 187-188), busca:

```lua
	Bool(notices, "restedNotices", L.OPT_RESTED_NOTICE, L.OPT_RESTED_NOTICE_TT)
	Settings.RegisterAddOnCategory(category)
```

y sustitúyelo por:

```lua
	Bool(notices, "restedNotices", L.OPT_RESTED_NOTICE, L.OPT_RESTED_NOTICE_TT)
	Header(notices, L.OPT_NOTICE_WAR)
	Bool(notices, "warSkull", L.OPT_WAR_SKULL, L.OPT_WAR_SKULL_TT, function() ns.WarWatch.Remark() end)
	Bool(notices, "warScreen", L.OPT_WAR_SCREEN, L.OPT_WAR_SCREEN_TT)
	Bool(notices, "warSound", L.OPT_WAR_SOUND, L.OPT_WAR_SOUND_TT)
	Bool(notices, "warChat", L.OPT_WAR_CHAT, L.OPT_WAR_CHAT_TT)
	Bool(notices, "warSightScreen", L.OPT_WAR_SIGHT_SCREEN, L.OPT_WAR_SIGHT_SCREEN_TT)
	Bool(notices, "warAsk", L.OPT_WAR_ASK, L.OPT_WAR_ASK_TT)
	Settings.RegisterAddOnCategory(category)
```

En `LevelMates/Settings.lua` (final de `S.QUIET_KEYS`, línea 191), busca:

```lua
"screenNotices", "sound", "stripNotices", "dingBanner" }
```

y sustitúyelo por:

```lua
"screenNotices", "sound", "stripNotices", "dingBanner", "warSightScreen" }
```

- [ ] **Paso 4: Ejecútala y mira cómo pasa**

```bash
node tools/run-lua-test.mjs LevelMates tests/war_settings.test.lua
```

Salida: `ok tests/war_settings.test.lua`.

- [ ] **Paso 5: Las pruebas vecinas siguen pasando**

```bash
node tools/run-lua-test.mjs LevelMates tests/settings_defaults.test.lua
node tools/run-lua-test.mjs LevelMates tests/settings_layout.test.lua
node tools/run-lua-test.mjs LevelMates tests/premium_feel.test.lua
```

Cada una imprime `ok …`.

- [ ] **Paso 6: Commit**

```bash
git add LevelMates/Settings.lua tests/war_settings.test.lua
git commit -m "feat(war): war notice switches under Options > Notices"
```

### Tarea 15: Puesta al día entre clientes (prueba de varios clientes)

**Files:**
- Create: `tests/war_sync.net.mjs`

Prueba de integración con `tools/lua-net.mjs` (varios clientes en un proceso, unidos por un GUILD falso y susurros), sobre el modelo de `tests/guild_notes_sync.net.mjs`. Cubre comportamiento ya construido: debe pasar a la primera. Si falla, es un fallo real de las tareas 4-7 (usa superpowers:systematic-debugging), no de la prueba.

- [ ] **Paso 1: Escribe la prueba que falla**

`tests/war_sync.net.mjs`:

```js
// tests/war_sync.net.mjs: the guild's war list reaches everyone, also whoever logs in later; a member's war declaration
// stays at home; a sighting reaches the guild with its zone and waypoint
import { Net } from '../tools/lua-net.mjs';
const net = new Net(['Ana', 'Ben', 'Cris']);
const fail = (what, got) => { console.error(what, got); process.exit(1); };
for (const n of ['Ana', 'Ben', 'Cris']) net.run(n, 'STUB.guildRoles = { Ana = 1 }; local _, ns = ...; ns.Roster.InvalidateGuildRoster()');
net.leave('Cris'); net.advance(5);
net.run('Ben', 'local _, ns = ...; ns.War.AddKiller("Malo Feo", { nt = "campea el cruce", kill = true })');
net.run('Ana', 'local _, ns = ...; ns.War.Declare("Los Rojos", "nos atacan")');
net.run('Ben', 'local _, ns = ...; ns.War.Declare("Los Azules")');
net.advance(3);
let got = net.run('Ana', 'local _, ns = ...; local k = ns.War.Killers()[1]; return k and (k.n .. "|" .. k.k .. "|" .. ns.War.Victims(k) .. "|" .. (k.nt or "")) or ""');
if (got !== 'Malo Feo|1|Ben|campea el cruce') fail('Ana sees:', got);
got = net.run('Ben', 'local _, ns = ...; local g = ns.War.Guilds(); return #g .. "|" .. (g[1] and g[1].n or "")');
if (got !== '1|Los Rojos') fail('Ben sees:', got);
// Cris logs in later, with Ben gone: Ana hands both lists over
net.leave('Ben'); net.join('Cris');
net.run('Cris', 'local _, ns = ...; ns.Roster.Announce()');
net.advance(15);
got = net.run('Cris', 'local _, ns = ...; local k, g = ns.War.Killers()[1], ns.War.Guilds()[1]; return (k and (k.n .. "|" .. ns.War.Victims(k)) or "") .. "|" .. (g and g.n or "")');
if (got !== 'Malo Feo|Ben|Los Rojos') fail('Cris sees:', got);
// Cris meets the killer: Ana hears where, with a waypoint
net.run('Cris', 'STUB.units.target = { name = "Malo", surname = "Feo", player = true, guild = "Los Rojos" }; STUB.Fire("PLAYER_TARGET_CHANGED")');
net.advance(2);
got = net.run('Ana', 'for i = #STUB.printed, 1, -1 do local l = STUB.printed[i]; if l:find("Malo Feo", 1, true) and l:find("Cris", 1, true) then return l end end; return ""');
if (!got.includes('Mulgore') || !got.includes('|Haddon:LevelMates:way:1412:50.0:50.0|h')) fail('Ana heard:', got);
console.log('ok tests/war_sync.net.mjs');
```

- [ ] **Paso 2: Ejecútala**

```bash
node tests/war_sync.net.mjs
```

Salida esperada: `ok tests/war_sync.net.mjs` (cubre lo construido en las tareas 4-7; si falla, depura esas tareas, no la prueba).

- [ ] **Paso 3: Commit**

```bash
git add tests/war_sync.net.mjs
git commit -m "test(war): the war list syncs to late joiners and sightings reach the guild"
```

### Tarea 16: README (inglés y español, con Privacidad y la excepción escrita), CHANGELOG y notas del `.toc`

**Files:**
- Modify: `README.md` (secciones What it does / Privacy / Policy / Commands y sus equivalentes en español)
- Modify: `CHANGELOG.md` (sección «Unreleased» arriba)
- Modify: `LevelMates/LevelMates.toc:3-4` (`## Notes` y `## Notes-esES`)

Sin prueba automática: el README no se comprueba. Las líneas `##` del `.toc` son comentarios para el ejecutor de pruebas, así que cambiar las notas no altera el orden de carga.

- [ ] **Paso 1: Aplica los cambios**


En `README.md` (mitad inglesa, antes de «### Officers»), busca:

```markdown
### Officers
- **Recruit tab**
```

y sustitúyelo por:

```markdown
### War list
- **Guild > War**: who kills the guild, and the guilds you are at war with. **Killers**: anyone adds a player who killed them; each victim keeps their own record and the guild sees them summed ("killed the guild 5 times", and whom). Whoever added it removes their own; officers remove any. **Guilds at war**: only the guild master and officers declare and end them, and any member of that guild counts. **My list** keeps your own, on this account only, never sent.
- **When a player kills you** in the open world (not in battlegrounds or arenas), a box asks where to add them (your list, the guild's, or no) with an optional note; a killer already on the guild's list just counts one more death. By hand: `/lm guerra apuntar [hermandad] [name][, note]` (your target, your last killer or a name) and `/lm guerra quitar <name>`.
- **When one is near** (nameplate, target or mouse-over): a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy (each with its switch, Options > Notices > War list). The guild hears where they were seen, with a [Waypoint] link: one sighting per enemy every 5 minutes, none from instances, never from your own list.

### Officers
- **Recruit tab**
```

En `README.md` (## Privacy, tras la viñeta «Only when you use them»), busca:

```markdown
(each with its switch).

What the whole guild sees
```

y sustitúyelo por:

```markdown
(each with its switch).
- **The war list**: the killers you add to the guild's list (name, class, guild, how many times they killed you, the zone and your note) and where you saw a listed enemy (the zone and, with "Share my position", your position) go to the guild; your own list never leaves your computer. To know who killed you, LevelMates reads the game's death recap once, half a second after you die: never in battlegrounds or arenas, never during a fight, never for anything else. It is the one written exception to "no combat data" (Options > Notices > "Ask about my killer" turns the question off).

What the whole guild sees
```

En `README.md` (## Policy), busca:

```markdown
Addon messages only, to your own guild. No combat data, ever.
```

y sustitúyelo por:

```markdown
Addon messages only, to your own guild. No combat data, ever, with one written exception: after you die, the game's death recap is read once to offer adding your killer to the war list (see Privacy).
```

En `README.md` (## Commands), busca:

```markdown
`/lm reclutar` (open a tab), 
```

y sustitúyelo por:

```markdown
`/lm reclutar`, `/lm guerra` (open a tab), `/lm guerra apuntar [hermandad] [name][, note]`, `/lm guerra quitar <name>` (the war list), 
```

En `README.md` (mitad española, antes de «### Oficiales»), busca:

```markdown
### Oficiales
- **Pestaña Reclutar**
```

y sustitúyelo por:

```markdown
### Lista de guerra
- **Hermandad > Guerra**: quién mata a la hermandad y las hermandades con las que estáis en guerra. **Asesinos**: cualquiera apunta a un jugador que lo ha matado; cada víctima lleva su propio registro y la hermandad los ve sumados («ha matado 5 veces a la hermandad», y a quién). Quien lo apuntó quita el suyo; los oficiales quitan cualquiera. **Hermandades en guerra**: solo las declaran y retiran el maestro y los oficiales, y cualquier miembro de esa hermandad cuenta. **Mi lista** guarda la tuya, solo en esta cuenta, y nunca se envía.
- **Cuando un jugador te mata** en mundo abierto (no en campos de batalla ni arenas), una ventana pregunta dónde apuntarlo (en tu lista, en la de la hermandad o no) con una nota opcional; si ya estaba en la lista de la hermandad, solo suma la muerte. A mano: `/lm guerra apuntar [hermandad] [nombre][, nota]` (tu objetivo, tu último asesino o un nombre) y `/lm guerra quitar <nombre>`.
- **Cuando hay uno cerca** (placa de nombre, objetivo o ratón): una calavera sobre su placa (espadas cruzadas si es de una hermandad en guerra), un aviso en pantalla, el sonido de aviso de banda y una línea en el chat con la nota, una vez cada 5 minutos por enemigo (cada cosa con su interruptor, Opciones > Avisos > Lista de guerra). La hermandad se entera de dónde lo han visto, con un enlace [Ruta]: un avistamiento por enemigo cada 5 minutos, ninguno desde instancias, nunca de tu lista personal.

### Oficiales
- **Pestaña Reclutar**
```

En `README.md` (## Privacidad, tras la viñeta «Solo cuando los usas»), busca:

```markdown
(cada uno con su interruptor).

Lo que ve toda la hermandad
```

y sustitúyelo por:

```markdown
(cada uno con su interruptor).
- **La lista de guerra**: los asesinos que apuntas en la lista de la hermandad (nombre, clase, hermandad, cuántas veces te han matado, la zona y tu nota) y dónde has visto a un enemigo apuntado (la zona y, con «Compartir mi posición», tu posición) van a la hermandad; tu lista personal nunca sale de tu ordenador. Para saber quién te ha matado, LevelMates lee el resumen de muerte del juego una vez, medio segundo después de morir: nunca en campos de batalla ni arenas, nunca durante el combate, nunca para otra cosa. Es la única excepción escrita a «nada de combate» (Opciones > Avisos > «Preguntar por mi asesino» quita la pregunta).

Lo que ve toda la hermandad
```

En `README.md` (## Política), busca:

```markdown
Solo mensajes de addon, a tu propia hermandad. Nada de combate, nunca.
```

y sustitúyelo por:

```markdown
Solo mensajes de addon, a tu propia hermandad. Nada de combate, nunca, con una excepción escrita: después de morir se lee una vez el resumen de muerte del juego para proponerte apuntar a tu asesino en la lista de guerra (ver Privacidad).
```

En `README.md` (## Comandos), busca:

```markdown
`/lm reclutar` (abren una pestaña), 
```

y sustitúyelo por:

```markdown
`/lm reclutar`, `/lm guerra` (abren una pestaña), `/lm guerra apuntar [hermandad] [nombre][, nota]`, `/lm guerra quitar <nombre>` (la lista de guerra), 
```

En `CHANGELOG.md` (arriba del todo), busca:

```markdown
# Changelog
```

y sustitúyelo por:

```markdown
# Changelog

## Unreleased

- **War list** (Guild > War): the guild's killers and the guilds at war, plus your own list (this account only, never sent). Anyone adds a player who killed them, one record per victim, summed for the guild; whoever added it removes their own and officers remove any. Only the guild master and officers declare and end wars; any member of that guild counts.
- **Who killed you**: after a death to a player outside battlegrounds and arenas, a box asks where to add the killer (your list, the guild's, or no) with an optional note; a killer already on the guild's list just counts one more death. It reads the game's death recap once after you die, the one written exception to "no combat data" (README, Privacy). By hand: `/lm guerra apuntar [hermandad] [name][, note]` and `/lm guerra quitar <name>`.
- **When one is near**: a skull over their nameplate (crossed swords for a guild at war), a notice on screen, the raid warning sound and a chat line with the note, once every 5 minutes per enemy, each with its switch under Options > Notices > War list. The guild hears where they were seen, with a [Waypoint] link.
```

En `LevelMates/LevelMates.toc` (línea `## Notes:`), busca:

```markdown
a guild wall, rares and help.|nAddon messages to your guild only. Nothing from combat.
```

y sustitúyelo por:

```markdown
a guild wall, rares, a war list and help.|nAddon messages to your guild only. Nothing from combat, save who killed you.
```

En `LevelMates/LevelMates.toc` (línea `## Notes-esES:`), busca:

```markdown
muro, raros y ayuda.|nSolo mensajes de addon a tu hermandad. Nada de combate.
```

y sustitúyelo por:

```markdown
muro, raros, lista de guerra y ayuda.|nSolo mensajes de addon a tu hermandad. Nada de combate, salvo quién te mató.
```

- [ ] **Paso 2: Comprueba**

```bash
grep -c "War list\|Lista de guerra" README.md   # 4 o más
grep -n "written exception\|excepción escrita" README.md   # Privacy, Policy, Privacidad y Política
head -12 CHANGELOG.md
node tests/policy.test.mjs
node tools/run-lua-test.mjs LevelMates tests/war_core.test.lua
```

La política da `ok policy` y la prueba `ok tests/war_core.test.lua` (el `.toc` sigue cargando).

- [ ] **Paso 3: Commit**

```bash
git add README.md CHANGELOG.md LevelMates/LevelMates.toc
git commit -m "docs(war): war list in the README (privacy and the written combat exception), changelog and addon notes"
```

### Tarea 17: Verificación final

**Files:** ninguno.

- [ ] **Paso 1: La suite completa**

```bash
npm test
```

Todo `ok …`, `ok tests/war_sync.net.mjs` y `ok policy`; código de salida 0.

- [ ] **Paso 2: Lo que queda en la rama**

```bash
git status --short
git log --oneline -17
grep -n "^War\|^WarWatch\|^WarDeath\|^WarView" LevelMates/LevelMates.toc
grep -rn "C_DeathRecap" LevelMates/ | grep -v WarDeath.lua   # nada
grep -rn "SendChatMessage" LevelMates/War*.lua             # nada
```

Árbol limpio, 16 commits nuevos encima del del plan, los cuatro archivos en el `.toc` (en ese orden, tras `GuildAnnouncements.lua`), y ninguna aparición de `C_DeathRecap` fuera de `WarDeath.lua` ni de chat en los archivos nuevos. **No hagas push**: avisa de que la fase 1 está lista para las pruebas en el juego.

## Spec coverage

| Punto del spec (fase 1) | Tarea |
|---|---|
| Tres listas: personal (cuenta, nunca se envía), asesinos de la hermandad, hermandades en guerra | 5 |
| `wk`: cualquiera apunta; borra el dueño o un oficial (`removerOwns`); id `NameKey(enemigo).NameKey(autor)` comprobado con `idOwner`; campos `n c g k w z nt`; 90 días | 5 |
| `wg`: solo maestro y oficiales (`accept`/`may`/`idOwner`, como `gan`); id `NameKey(hermandad)`; `n nt`; 180 días | 5 |
| Contador por víctima: cada miembro su registro, la lista suma | 5, 10 |
| `War.Find(nombre, hermandad)`, `War.Killers()`, `War.Guilds()`, `War.UnitName(unit)`, `War.UnitGuild(unit)` | 4, 5 |
| Nombres «Nombre Apellido» de otros jugadores; `GetGuildInfo(unit)` con `pcall` y `ns.Plain`; secretos = «no sé» | 3, 4, 5, 6 |
| Detección por placa (`NAME_PLATE_UNIT_ADDED`), objetivo y ratón | 6 |
| Calavera sobre la placa (espadas si es de hermandad en guerra), con `pcall` (placa protegida: sin calavera, el resto del aviso sí) | 6 |
| Aviso en pantalla, sonido de aviso de banda, línea en el chat con la nota | 6 |
| Una vez cada 5 minutos por enemigo (otra vez si desaparece 5 minutos) | 6 |
| Avistamientos `ws` solo de listas de la hermandad, con zona y enlace de ruta como los raros | 7 |
| Quien envía no repite en 5 min; quien recibe no muestra dos veces en 5 min; no envía si lo recibió en 2 min | 7 |
| Avistamientos ajenos: línea en el chat; en pantalla solo con la opción (apagada por defecto) | 7, 14 |
| Dentro de una instancia: sin avistamientos, avisos locales sí | 7 |
| `C_DeathRecap` solo en `WarDeath.lua`, tras `PLAYER_DEAD`, nunca en campos de batalla/arenas | 8, 9 |
| Primer jugador del resumen en 20 s; resumen vacío, secreto o igual al anterior: sin pregunta | 9 |
| Ya en la lista de la hermandad: suma la muerte y lo dice en el chat, sin preguntar | 9 |
| Ventana «Te ha matado X. ¿Dónde lo apuntas?» con En mi lista / En la de la hermandad / No y nota (100) | 12 |
| Pestaña Hermandad → Guerra: vistas Asesinos (contador, quién lo apuntó, última vez visto y dónde) y Hermandades (nota) | 10 |
| Filtro «Mi lista» | 10 |
| Añadir a mano; declarar guerra (oficiales); quitar (dueño u oficial); terminar guerra (oficiales) | 11 |
| `Board.lua`: registro de la subpestaña `war` en los enganches de `announcements` | 10, 11 |
| Opciones de avisos (calavera, pantalla, sonido, chat, avistamientos ajenos en pantalla, preguntar al morir) y valores por defecto | 3, 14 |
| Textos en inglés y español | 2 |
| `/lm guerra`, `/lm guerra apuntar [hermandad] [nombre][, nota]` (objetivo, último asesino o nombre), `/lm guerra quitar <nombre>` | 13 |
| `policy.test.mjs`: `C_DeathRecap` solo en `WarDeath.lua`; nada de chat sin clic | 8, 17 |
| README (inglés y español), Privacidad y la excepción escrita; CHANGELOG (Unreleased) | 16 |
| Orden de archivos en el `.toc` | 4, 6, 9, 10 |
| Puesta al día entre clientes (modelo `guild_notes_sync.net.mjs`) | 15 |
| Formas de datos compatibles con la fase 2 (`wb`/`wc`/`wa`, `bty`/`bhd`, `LMB1`) | 5 (sin cambios en `Feed.lua` ni en `Discord`) |

Fuera de esta fase (spec, fase 2): `Bounty.lua`, `WantedPoster.lua`, recompensas, reclamaciones y aprobación, `UnitIsDead`/`UnitAffectingCombat`, anuncios en el chat de la hermandad y en Discord, entradas del muro y el bot.

## In-game checks

Antes de dar la fase 1 por buena (spec, «Pruebas en el juego», puntos de la fase 1):

1. Morir dos veces seguidas a manos de otro jugador fuera de campos de batalla y arenas: sale la pregunta con su nombre las dos veces (la segunda muerte no se salta); en un campo de batalla, no. *(Comprueba aquí que `C_DeathRecap.GetRecapIDs`, `C_DeathRecap.GetRecapEvents` y los campos `sourceName`, `sourceGUID`, `timestamp` existen en Forever y que el nombre llega como «Nombre» o «Nombre Apellido»; si cambian, solo se toca `WD.KillerOf`/`latest` en `WarDeath.lua`.)*
2. Ver a un enemigo apuntado: calavera, aviso, sonido y línea; no se repite antes de 5 minutos. *(Comprueba también una zona de placas protegidas: el aviso sale sin calavera y sin errores de Lua.)*
3. Un enemigo de una hermandad en guerra sin apuntar: espadas y aviso. *(Comprueba que el icono `Ability_DualWield` se lee bien sobre la placa.)*
4. Otro miembro conectado recibe el avistamiento con su zona. *(Y el enlace [Ruta] pone el punto de ruta.)*
