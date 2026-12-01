# Lista de guerra: asesinos, hermandades en guerra y recompensas — diseño

Proyecto 9. Fecha: 2026-12-01. Pedido por el usuario: la funcionalidad del addon DeathList ("recuerda quién te mató en JcJ y avisa cuando vuelve a aparecer") **para toda la hermandad**, "incluso poner hermandades con las que estamos en guerra"; "que los oficiales puedan dar recompensas"; "anunciar por Discord también y por el chat de hermandad, como una pantalla de se busca, que esté chulo, rollo guild, además del personal de cada uno". DeathList 0.0.1-beta (Marris, CurseForge, "All Rights Reserved") se leyó para entenderlo; no se copia código.

Se construye en **dos fases**, cada una usable por sí sola:

- **Fase 1 — La lista y los avisos:** lista personal, lista de la hermandad (asesinos), hermandades en guerra, detección, avisos y avistamientos compartidos.
- **Fase 2 — Recompensas y carteles:** recompensas de oficiales (oro y/o DKP), reclamación y aprobación, cartel de SE BUSCA en el juego, anuncio en el chat de la hermandad y cartel en Discord (con el bot `levelmates-bot`).

## Lo que sabemos de Forever (y condiciona todo)

- El registro de combate está cerrado a los addons. DeathList saca al asesino del **resumen de muerte** (`C_DeathRecap`), leído medio segundo después de `PLAYER_DEAD`: el primer jugador del resumen en los 20 s anteriores a la muerte. Está publicado para Forever y funciona; aun así, la API exacta se comprueba en el juego antes de dar la fase 1 por buena (ver *Pruebas en el juego*).
- Un jugador se detecta solo por su **placa de nombre** (`NAME_PLATE_UNIT_ADDED`), el **objetivo** (`PLAYER_TARGET_CHANGED`) o el **ratón** (`UPDATE_MOUSEOVER_UNIT`). Los raros (`Rares.lua`) ya usan objetivo y ratón.
- Los nombres de Forever son "Nombre Apellido" (el segundo valor de `UnitName` es el apellido, no el reino; `ns.Me()` ya lo resuelve para mí). Para otros jugadores no hay ayuda todavía.
- La hermandad de otro jugador sale de `GetGuildInfo(unit)`: nunca se ha usado con otra unidad que `"player"`, así que va con `pcall` y `ns.Plain`.
- Nombres, GUID y textos pueden ser **valores secretos**: toda lectura pasa por `ns.Plain`, toda comparación por `ns.Same`; un secreto o un fallo es "no sé", nunca un aviso falso.
- Las placas de nombre de enemigos pueden ser marcos protegidos en algunas zonas: añadir la calavera va con `pcall`; si falla, el aviso sigue sin calavera.
- Un mensaje de addon por hermandad dentro de una instancia vuelve bloqueado: los avistamientos solo salen fuera de instancias (como los raros).
- Todo lo que va a un chat (hermandad o Discord enlazado) sale **de un clic** (norma del addon, vigilada por `tests/policy.test.mjs`).

## La norma "Nada de combate" y su excepción

El diseño v1 dice "Nada de combate, nunca", y `tests/policy.test.mjs` falla si aparece una API de combate. El usuario aprobó (2026-12-01) **una excepción pequeña y escrita**:

1. **Resumen de muerte, solo después de morir.** Se lee `C_DeathRecap` una vez, tras `PLAYER_DEAD`, para proponer apuntar al asesino. Nunca durante el combate, nunca para otra cosa.
2. **Reclamar recompensas** solo mira si el enemigo que tienes en el objetivo está muerto (`UnitIsDead("target")`) y si tú estabas en combate (`UnitAffectingCombat("player")`), estados básicos de unidad; nada del registro de combate. La prueba la da el oficial al aprobar.
3. La excepción se escribe en el README (Privacidad) y en `policy.test.mjs`: `C_DeathRecap` solo puede aparecer en `WarDeath.lua`; el resto de APIs de combate siguen prohibidas en todo el addon.

## Decisiones

1. **Tres listas.**
   - **Personal:** solo la ves tú; guardada en la cuenta (todos tus personajes), nunca se envía.
   - **Asesinos de la hermandad:** jugadores sueltos. **Cualquiera** apunta. Quita su propia entrada quien la puso; **los oficiales quitan cualquiera**.
   - **Hermandades en guerra:** solo las **declaran y retiran el maestro y los oficiales**. Cualquier miembro de esa hermandad salta en los avisos aunque no esté apuntado.
2. **Al morir en JcJ** (fuera de campos de batalla y arenas): si el resumen da un jugador, una ventana pregunta «Te ha matado X. ¿Dónde lo apuntas?» con **En mi lista**, **En la de la hermandad** o **No**, y una nota opcional (100 caracteres). Si ya estaba en la lista de la hermandad, no pregunta: suma la muerte y lo dice en el chat. Si no hay asesino legible, no pregunta nada (y `/lm guerra apuntar` sigue disponible con tu objetivo o un nombre).
3. **Contador por víctima.** Cada miembro que apunta (o vuelve a morir a manos del mismo) lleva **su propio registro** del enemigo, con sus muertes; la lista suma los de todos. Así nadie pisa el registro de otro y el contador es "ha matado N veces a la hermandad".
4. **Avisos al verlo** (cada uno se puede apagar en Opciones → Avisos):
   - calavera sobre su placa (espadas cruzadas si es de una hermandad en guerra);
   - aviso en el centro de la pantalla;
   - sonido (el de aviso de banda);
   - línea en el chat con la nota y, si lo hay, la recompensa.
   Un mismo enemigo avisa **una vez cada 5 minutos** (vuelve a avisar si desaparece 5 minutos y reaparece).
5. **Avistamientos compartidos** (solo listas de la hermandad, nunca la personal): al verlo, el addon manda a la hermandad «Fulano (asesino de Mengano) visto en Bosque de Argénteos», con un enlace de ruta como los raros. Quien envía no repite el mismo enemigo en 5 minutos; quien recibe no muestra el mismo enemigo dos veces en 5 minutos, y **no envía** si ya recibió ese avistamiento en los últimos 2 minutos (diez miembros que lo ven a la vez = un aviso). Los compañeros lo ven como línea en el chat; el aviso en pantalla para avistamientos ajenos es una opción (apagada por defecto).
6. **Recompensas (fase 2), solo maestro y oficiales.** Sobre un asesino o una hermandad en guerra: **oro**, **DKP** o **las dos**, con cantidad; **una vez** o **cada cabeza** (con un máximo al día por cazador, 3 por defecto); caducidad (1 día a 4 semanas, o sin fecha). En una hermandad en guerra vale cualquier miembro de esa hermandad.
7. **Reclamar y aprobar (fase 2).** Si un enemigo con recompensa muere estando en tu objetivo y tú estabas en combate en los 10 s anteriores, sale **«Reclamar recompensa»** (también desde la pestaña durante 15 minutos). La reclamación llega a los oficiales, que **aceptan o rechazan**. Aceptar con DKP apunta en el libro de DKP (`LT.Post`, tipo `adj`, con el id de la reclamación como operación: nunca dos veces). Aceptar con oro deja «oro pendiente de pagar a X»; el oficial lo marca **pagado** cuando lo entrega a mano. El addon **nunca mueve oro**.
8. **Carteles y anuncios (fase 2).**
   - **Cartel de SE BUSCA en el juego:** al ponerse una recompensa, a todos los conectados les sale un cartel de pergamino (icono de la clase, nombre, hermandad, muertes a la hermandad, recompensa, nota del oficial, última vez visto). Se cierra con un clic; en Opciones se puede apagar que salga solo. Siempre se puede abrir desde la pestaña.
   - **Chat de la hermandad:** botón «Anunciar en el chat» (cartel en 3–4 líneas de texto) al poner una recompensa y al aceptar un cobro. Solo con clic.
   - **Discord:** botón «Anunciar en Discord»: una línea con marca `[LMB1 …]` al canal enlazado (como los grupos); el bot la lee y mantiene un cartel por recompensa en `#se-busca`. Solo con clic.
   - **Muro de la hermandad:** "Mengano ha puesto precio a la cabeza de Fulano" y "Mengano ha cobrado la cabeza de Fulano".
9. **Clasificación de cazadores (fase 2):** cabezas cobradas (aceptadas), de la semana y en total, en la pestaña.
10. **Una pestaña nueva del tablón**, Hermandad → **Guerra**, con tres vistas: *Asesinos* (contador, quién los apuntó, última vez visto y dónde, recompensa si la hay), *Hermandades* (en guerra, nota, recompensa) y, en fase 2, *Recompensas* (activas, reclamaciones pendientes para oficiales, oro pendiente, cazadores). Tu lista personal se ve con un filtro «Mi lista».

## Datos

Todo lo compartido usa el sistema de registros del tablón (`Sync.lua`). Ids con `[%w_.-]`, 24 caracteres como mucho; claves de nombre con `ns.NameKey`.

| Tipo | Clase | Quién escribe | Id | Campos | Vida |
|---|---|---|---|---|---|
| `wk` asesino | board | cualquiera; borra el dueño o un oficial (`removerOwns`) | `NameKey(enemigo).NameKey(autor)` (`idOwner` lo comprueba) | `n` nombre (texto 48), `c` clase (palabra 16, opcional), `g` hermandad (texto 48, opcional), `k` muertes (1–999), `w` última víctima (texto 48), `z` zona (texto 40), `nt` nota (texto 100, opcional) | 90 días desde el último cambio |
| `wg` hermandad en guerra | board | solo oficiales (`accept`/`may`/`idOwner`, como `gan`) | `NameKey(hermandad)` | `n` nombre (texto 48), `nt` nota (texto 100, opcional) | 180 días |
| `ws` avistamiento | mensaje suelto (no se guarda) | cualquiera | — | `n` nombre (texto 48), `z` zona (texto 40), `x`,`y` (0–1000, opcionales), `m` mapa (entero, opcional) | — |
| `wb` recompensa (fase 2) | board | solo oficiales | aleatorio (8) | `t` `p`/`g` (jugador o hermandad), `n` nombre, `go` oro (0–100000), `dk` DKP (0–10000), `rp` `once`/`each`, `cap` máx./día (1–20), `nt` nota | hasta su caducidad (máx. 1 año) |
| `wc` reclamación (fase 2) | board | el cazador | `idRecompensa.NameKey(cazador).n` | `b` id de recompensa, `n` enemigo muerto, `z` zona, `at` hora | 30 días |
| `wa` decisión (fase 2) | board | solo oficiales | el id de la reclamación | `s` `ok`/`no`, `pd` oro pagado (0/1), `lk` id del apunte DKP (opcional) | 365 días |

- **Personal:** `ns.db.warPersonal[NameKey] = { n, c, g, nt, k, at }`, solo local.
- **Muro:** el tipo `fe` amplía su lista con `bty` (recompensa puesta) y `bhd` (cabeza cobrada). Las versiones antiguas descartan esas entradas (la validación es estricta); no rompe nada.
- **Discord (fase 2):** formato `[LMB1 id=<recompensa> ev=new|claim|end t=p|g n=<Nombre_Apellido> g=<Hermandad> c=<CLASE> go=<oro> dk=<dkp> by=<oficial> k=<cazador> cl=<reclamación> rp=once|each ex=<fin>]` + texto para personas. `k` y `cl` (el id de la reclamación `wc`, ≤ 24 caracteres, para que el bot no cuente dos veces una reclamación anunciada dos veces) van solo en `ev=claim`; `ex` (fin en minutos desde 1970, UTC) solo en `ev=new`. Mismas reglas que `docs/discord-tag.md` (valores sin espacios —`_`—, sin `[ ] = |`; la línea entera ≤ 236 bytes; la marca primero). Se documenta en `docs/discord-tag.md` como un segundo formato.

## Piezas

| Archivo | Qué hace | Fase |
|---|---|---|
| `War.lua` | Las tres listas: registros `wk`/`wg`, lista personal, consultas (`War.Find(nombre, hermandad)` → entrada o nil, `War.Killers()`, `War.Guilds()`), permisos, añadir/quitar. Ayuda `War.UnitName(unit)` (Nombre Apellido de otra unidad, como `ns.Me()`) y `War.UnitGuild(unit)`. | 1 |
| `WarWatch.lua` | Detección (placas, objetivo, ratón), calaveras/espadas en placas, avisos y su anti-spam, avistamientos `ws` (enviar, recibir, deduplicar, enlace de ruta). | 1 |
| `WarDeath.lua` | Única pieza que lee `C_DeathRecap`: tras `PLAYER_DEAD`, fuera de campos de batalla/arenas, saca al asesino y abre la pregunta. | 1 |
| `WarView.lua` | La pestaña Guerra (vistas, filas, detalle, añadir a mano, declarar guerra) y el diálogo de muerte. | 1 (+2) |
| `Bounty.lua` | Registros `wb`/`wc`/`wa`, reglas de cobro (una vez/cada cabeza, máximo al día, caducidad), detección de "murió en tu objetivo", aprobación, DKP con `LT.Post`, oro pendiente/pagado, clasificación. | 2 |
| `WantedPoster.lua` | El cartel de SE BUSCA (ventana de pergamino con `Skin`), el texto para el chat de la hermandad y la línea `[LMB1]` para Discord. | 2 |
| `Board.lua` | Registra la subpestaña `war` en Hermandad (los puntos de enganche que ya usa `announcements`). | 1 |
| `Settings.lua`, `Core.lua` | Opciones de avisos (calavera, pantalla, sonido, chat, avistamientos ajenos en pantalla, preguntar al morir; fase 2: cartel automático) y sus valores por defecto (todo encendido salvo avistamientos ajenos en pantalla). | 1 (+2) |
| `Locales/enUS.lua`, `esES.lua` | Textos en inglés y español. | 1, 2 |
| `levelmates-bot` | `src/bounty-tag.js` (lee `[LMB1]`), tarjeta de SE BUSCA en `#se-busca` (`BOUNTY_CHANNEL_ID`), una por recompensa: nueva, actualizada al cobrarse, quitada al terminar o caducar. | 2 |

Comandos: `/lm guerra` (abre la pestaña), `/lm guerra apuntar [nombre][, nota]` (tu objetivo, el último asesino o el nombre; a tu lista personal o, con `hermandad` delante, a la de la hermandad), `/lm guerra quitar <nombre>`.

## Qué puede fallar

- **Resumen de muerte vacío, secreto o igual al anterior:** no hay pregunta; el comando manual sigue.
- **Nombre o hermandad secretos:** no se compara ni se avisa ("no sé").
- **Placa protegida:** sin calavera; el resto del aviso sí.
- **Dentro de una instancia:** no salen avistamientos; los avisos locales sí.
- **Mensajes perdidos:** los registros `wk`/`wg`/`wb`/`wc`/`wa` llegan con la puesta al día del tablón al conectarse; los avistamientos son efímeros y se pueden perder.
- **Un miembro no oficial intenta declarar guerra, poner recompensas o aprobar:** se rechaza al recibir (`accept`/`may`), como los anuncios.
- **Dos oficiales aprueban la misma reclamación:** gana la última decisión (rev), y el apunte DKP usa el id de la reclamación como operación: nunca se paga dos veces.
- **El chat o el canal de Discord bloqueados:** el botón avisa de que no se pudo; nunca se reintenta solo.
- **Un cazador que se finge muerto (Fingir muerte):** cuenta como muerto para ofrecer la reclamación; la prueba es el oficial que la aprueba.
- **Dos oficiales aceptan a la vez dos reclamaciones distintas de una recompensa `once`:** las dos pueden cobrar (cada una con su apunte DKP y su oro pendiente) antes de que llegue la retirada; es un riesgo aceptado.

## Pruebas

- Con el entorno de pruebas del addon (`tools/wow-stub.lua`, `npm test`): listas y permisos (modelo `tests/guild_notes.test.lua`), avisos y avistamientos (modelo `tests/rares.test.lua`), anti-spam y deduplicación, lectura del resumen de muerte con un `C_DeathRecap` falso (incluido vacío y secreto), nombres "Nombre Apellido" y valores secretos, la pestaña (modelo `tests/guild_announcements.test.lua`), y la puesta al día entre clientes (modelo `tests/guild_notes_sync.net.mjs`).
- `policy.test.mjs`: `C_DeathRecap` solo en `WarDeath.lua`; nada de chat sin clic.
- Fase 2: reglas de cobro, DKP idempotente, oro pendiente/pagado, el formato `[LMB1]` (≤ 236 bytes, valores limpios), y en el bot sus propias pruebas (`node --test`).

## Pruebas en el juego (antes de dar cada fase por buena)

1. Morir dos veces seguidas a manos de otro jugador fuera de campos de batalla y arenas: sale la pregunta con su nombre las dos veces (la segunda muerte no se salta); en un campo de batalla, no.
2. Ver a un enemigo apuntado: calavera, aviso, sonido y línea; no se repite antes de 5 minutos.
3. Un enemigo de una hermandad en guerra sin apuntar: espadas y aviso.
4. Otro miembro conectado recibe el avistamiento con su zona.
5. Fase 2: poner una recompensa → cartel a todos; anunciarla en el chat y en Discord → cartel en `#se-busca`; reclamar → aprobar → DKP apuntado una vez / oro pendiente → pagado; el cartel de Discord se actualiza.

## Fuera de alcance

- Leer el registro de combate o cualquier otra API de combate.
- Mover oro, enviar correo o comerciar automáticamente.
- Avisos fuera del juego que no pasen por un clic (nada de Discord automático).
- Avistamientos de la lista personal a la hermandad.
- Compartir listas con otras hermandades.
