# Suicide Kings y consulta por susurro (`!info`) — diseño

Proyecto 10, bloque 4. Fecha: 2026-12-08. Pedido por el usuario: "que el addon tenga todas las opciones", "lo más configurable posible". Diseño aprobado en la conversación ("ok"). Ya están hechos los bloques 1 (EPGP), 2 (variantes de DKP) y 3 (SR+). Después viene el bloque 5 (EP para suplentes).

## Restricciones (aprendidas en los bloques 1-3)

- Un cliente antiguo rechaza **el registro o mensaje entero** si trae un campo o un valor que no conoce. Lo ya publicado no se toca: `lru`, `lrx`, `lk`, `la`, `lr`, `lrl`, `lro`, `lb`, `ls` y `lq`. Para lo nuevo se crean tipos nuevos.
  - **Excepción:** el modo de sesión `ls.m` se amplía con un valor nuevo, igual que `epgp` y `dkpfix`. Los clientes antiguos no ven la tarjeta, y queda documentado.
- Los campos de datos nunca se llaman `id`, `v`, `e` ni `o`.
- Lo que escriben los oficiales lleva ids deterministas y `may(rec, who, f)`, para que las copias converjan.
- `ns.Say` aplica `string.format` al texto: nada de `%` suelto. Los textos van en los dos idiomas y con su prueba de traducciones.
- **Norma del addon:** nada sale al chat sin un clic. La vigila `tests/policy.test.mjs`. `!info` es la única excepción: va desactivada por defecto, la activa cada oficial y queda explicada en la prueba de la norma.

## Suicide Kings (SK)

1. **La lista como libro de movimientos.** No se guarda la lista entera en un registro, sino un libro solo-añadir de movimientos. Un registro nuevo, `lsk`, lo escriben los oficiales y dura 365 días. Hay cinco tipos de movimiento:
   - `add`: entra alguien, al final o en un puesto al azar con una semilla determinista;
   - `del`: sale alguien;
   - `move`: un oficial lo pone en el puesto N;
   - `win`: gana un objeto;
   - `reset`: la lista vuelve a un orden dado. Este orden viaja en varios registros si no cabe en uno.

   Todos los clientes rehacen la lista recorriendo los movimientos en el mismo orden (hora del servidor y luego id), igual que en EPGP. Así ninguna versión de la lista se pisa con otra.
2. **Ajustes** (registro nuevo `lsko`, en la página de Reglas, visibles cuando el modo es SK):

   | Ajuste | Valores | Por defecto |
   |---|---|---|
   | Listas | `one` (una) / `two` (principal y secundario, cada una con su orden) | una |
   | El ganador baja | `all` (al fondo de toda la lista) / `present` (solo salta a los presentes: los ausentes conservan su puesto) | toda la lista |
   | Los nuevos entran | `bottom` (al final) / `random` (al azar) | al final |
   | Entrada automática | sí / no: al verlo en una banda, quien no esté en la lista entra solo (lo apunta un oficial) | sí |

3. **Modo de reparto «SK».** Es un modo más, junto a consejo, DKP, tiradas y EPGP, y viaja con `ls.m = "sk"`. La tarjeta muestra Principal, Secundario y Pasa.
   - **Ventana del maestro:**
     1. los de principal, por su puesto en la lista de principal;
     2. los de secundario, por su puesto en la lista de secundario (o en la única lista);
     3. los que no respondieron;
     4. los que pasan.

     El maestro asigna con un clic.
   - **Al asignar** se apunta un movimiento `win` en la lista de la respuesta. Con dos listas, quien gana como secundario solo baja en la de secundario.
   - **Cancelar o corregir** la asignación apunta el movimiento contrario, que devuelve al ganador a su puesto: los movimientos se rehacen sin ese `win`, del mismo modo que el `refund` de EPGP se coloca en la hora del original.
4. **Pantallas:**
   - **Hermandad → Botín, vista «Lista SK»:** puesto, nombre y último objeto ganado.
   - **Oficiales:** subir y bajar puestos, añadir, quitar, y reiniciar la lista por orden alfabético o al azar, siempre con confirmación.
   - **Copia para Discord:** la lista en texto.
   - **Tooltip:** «Tu puesto SK: 7».

## Consulta por susurro (`!info`)

5. **Ajuste personal de cada oficial,** guardado por personaje y no en el tablón: «Responder a `!info` por susurro». Va desactivado por defecto.
   - **Palabras que escucha** (configurables): `!info`, `!dkp`, `!ep` y `!sk`.
   - **Quién recibe respuesta:** solo gente de la hermandad, como mucho una respuesta por persona cada 30 segundos y 20 por minuto en total. Nunca en combate de jefe; la respuesta se aplaza hasta que acabe el combate.
   - **La respuesta:** una línea por susurro con lo que aplique en ese momento:
     - DKP: saldo;
     - EPGP: EP, GP y PR;
     - SK: puesto en cada lista;
     - SR+: bonus por sus reservas de esta ronda.

     Si no tiene nada: «No tienes puntos apuntados».
   - **Duplicados:** solo contesta quien esté activo y sea oficial. Si dos oficiales lo tienen activado, contesta el de nombre alfabético más bajo entre los conectados con el ajuste activado (lo anuncian en el saludo de sincronización), o como mínimo se acepta que contesten dos.
6. **La norma de no hablar en el chat:** `tests/policy.test.mjs` sigue en verde. Se añade solo esta excepción, con un comentario que explica que es una opción del oficial y que está desactivada por defecto.

## Fuera de alcance

Varias listas SK por banda o por instancia, e importar una lista desde otro addon.

## Pruebas

- **Lista SK:**
  - rehacer la lista con `add`, `del`, `move` y `win`;
  - ganador al fondo de toda la lista, o solo entre los presentes;
  - una lista o dos;
  - los nuevos al final o al azar con semilla determinista;
  - la entrada automática;
  - cancelar un `win`;
  - dos oficiales que escriben a la vez convergen (prueba de red).
- **Modo SK:** la sesión, la tarjeta, el orden de la ventana y el `win` al asignar.
- **Pantallas:** la vista de la lista, los controles de los oficiales, la copia para Discord, la tooltip y la columna de Reglas.
- **`!info`:**
  - desactivado no contesta;
  - activado contesta a gente de la hermandad;
  - no contesta a desconocidos;
  - límites de frecuencia;
  - se aplaza en combate de jefe;
  - el contenido en cada modo;
  - la prueba de la norma sigue en verde.
- **Textos:** en los dos idiomas.

## Decisiones de implementación

Lo que el diseño dejaba abierto y cómo quedó (rama `feat/sk-info`).

### Registros

- **`lsko`** (id `"rules"`, solo oficiales, `writerOwns`): `on` (el modo es SK), `ls` (`one`/`two`), `dr` (`all`/`present`), `nw` (`bottom`/`random`), `au` (0/1). Por defecto: apagado, una lista, al fondo de toda la lista, al final, entrada automática activada.
- **`lsk`** (365 días, `relayMax` 5000): `k` (`add`, `del`, `move`, `win`, `reset`), `n` (nombre), `l` (`main`/`os`), `at` (la hora del movimiento), `r` (1: entra al azar), `p` (puesto), `a` (la asignación), `i` (el objeto), `x` (1: victoria retirada), `g`, `q`, `m` (grupo, número y total de un reinicio) y `s` (nombres: el orden de un reinicio o los presentes de una victoria). Ningún campo se llama `id`, `v`, `e` ni `o`.
- **Dónde vive el modo.** Como `lre.on` en EPGP: `lsko.on`, nunca `lru.md`. Elegir EPGP apaga SK y elegir SK apaga EPGP. Si se cruzan (dos oficiales a la vez, o un oficial con una versión anterior que enciende EPGP), gana el registro más nuevo de los dos, y EPGP si empatan. La tooltip de EPGP y su aviso de bajada miran ahora el modo efectivo, no solo `lre.on`.

### La lista

- **Orden del recorrido:** `at` (se fija al escribir el movimiento y se conserva si se reescribe) y luego el id. Los ids de los movimientos normales llevan un contador con ceros delante, para que dos clics del mismo oficial en el mismo segundo no se desordenen. Varias entradas automáticas del mismo momento van por id: el mismo orden en todos los clientes, aunque no sea el del grupo. Dos victorias del mismo segundo van por el hash de su asignación (su id sale de ella): un orden fijo, el mismo en todos los clientes, aunque no sea el de los clics.
- **`add` y `del` valen para las dos listas** (uno está en SK o no está); `move`, `win` y `reset` son de una lista. Así, al pasar de una lista a dos, la de secundario empieza con el orden de entrada, sin los movimientos de la principal.
- **Alguien en una sola de las dos listas** (tras reiniciar la otra): un `move` para un nombre que no está en esa lista no hace nada (nunca mete a nadie); una victoria de quien no está en ninguna lista lo pone al fondo de las dos antes de contar la victoria; añadir (a mano o solo) se rechaza solo si el nombre está en las dos, y el `add` rellena la que le falta.
- **Quién puede reescribir un registro de otro:** solo las victorias, los registros de un reinicio y las entradas automáticas, que tienen ids deterministas. Un movimiento normal es siempre de quien lo escribió.
- **Ganador entre los presentes:** la victoria guarda los presentes (el grupo del maestro al asignar). Sin grupo (una asignación a mano lejos de la banda) baja al fondo de toda la lista. Quien gana sin estar en la lista entra al final.
- **El movimiento contrario:** es la misma victoria reescrita con `x = 1` (su id sale de la asignación); el recorrido la salta. Una copia sin `x` nunca deshace la retirada. Si un oficial recibe una retirada más vieja que la victoria que tiene (relojes distintos, o una cancelación escrita antes de que llegara la victoria), la reescribe más nueva para que la tomen todos, igual que el cierre de ronda de SR+.
- **Corregir:** la victoria pasa al nuevo ganador en la hora de la original y con sus presentes.
- **Reiniciar:** tres maneras, alfabético, al azar (con una semilla del id del reinicio) y «tal como está». Esta última no estaba en el diseño: sirve para empezar de nuevo un libro largo, porque el libro dura un año y quien entra tarde recibe como mucho los 5000 movimientos más nuevos. Se reinicia cada lista en uso con todos los que estén en alguna. El orden va en registros de 400 letras como mucho, y un reinicio no cuenta hasta que llegan todos sus registros.
- **La foto anual:** los movimientos caducan al año, también los `add` y los reinicios, así que una lista que depende de movimientos viejos perdería a los de siempre. El cliente de un oficial escribe solo un reinicio «tal como está» de las dos listas cuando el reinicio completo más nuevo (o, sin ninguno, el `add` más viejo) tiene 300 días. Se comprueba 5 minutos después de entrar y una vez al día, nunca mientras llega una puesta al día de `lsk`. El grupo sale de la fecha en que tocaba y de la lista, así que dos oficiales escriben los mismos registros. Va justo detrás del movimiento más nuevo (el orden que lleva ya los incluye todos). Avisa al oficial que lo escribe y a los oficiales que lo oyen en vivo. Un reinicio a mano también espera si la lista aún está llegando.
- **Puesta al día:** cada registro que llega solo tira la caché (el recorrido se rehace al leer) y las pantallas oyen un solo `LM_LOOT_CHANGED` por cada medio segundo de ráfaga.
- **Entrada automática:** solo la gente de la hermandad del grupo de banda (y el propio oficial), al abrirse la banda, al matar un jefe y al abrir una sesión de botín. El id sale del nombre y del movimiento que lo sacó por última vez de la lista: dos oficiales escriben el mismo registro, y quien fue quitado vuelve a entrar si se le vuelve a ver.

### Pantallas y sesión

- **Ventana del maestro:** la columna de puntos enseña el puesto en la lista de la respuesta. No hay coste. Quien no está en la lista va detrás de los que sí están, por nombre.
- **Tarjeta:** los botones llevan mi puesto: «Principal (#3)» y «Secundario (#5)».
- **Vista «Lista SK»:** está siempre en el menú de vistas, aunque el modo no sea SK.
  - Subir, bajar, quitar y reiniciar piden confirmación.
  - «Poner en un puesto» pide el número, que ya es la confirmación.
  - «Añadir» pide el nombre.
- **Tooltip:** solo en modo SK, en objetos desde la calidad mínima de las reglas. Con dos listas dice los dos puestos.
- Los puntos de jefe y de asistencia siguen yendo a DKP en modo SK.
- **Apellidos:** los nombres del grupo y los candidatos del despojo maestro llevan el apellido («Nombre Apellido», como `ns.Me`), así que la entrada automática, los presentes de una victoria y la propia victoria usan el nombre de la hermandad.
- **Despojo maestro del juego:** un objeto repartido desde el desplegable del propio juego, y no con Asignar, no apunta victoria SK; el oficial mueve al ganador a mano.

### `!info`

- **Dónde se guarda:** en `ns.char.infoReply`, con la clave de la hermandad, igual que el aviso de hermandad: encendido solo para la hermandad en la que se encendió. Las palabras van en `ns.char.infoWords`.
- **Dónde se activa:** en la página de Reglas, junto a Guardar (solo oficiales; se guarda al momento, sin pulsar Guardar), y con `/lm info on|off|palabras …`. Las opciones de la cuenta (`ns.db.settings`) no valen, porque son de todos los personajes.
- **Contenido:**
  - DKP solo en modo DKP; EPGP solo en EPGP; SK solo en SK.
  - SR+ siempre que esté activo, con el bonus de cada reserva suya que cuenta.
  - Los objetos van por su nombre, sin enlace.
  - Una línea, con «[Forever Guild]» delante, cortada a 255 bytes.
- **Palabras:** cada una empieza por un signo (`!`, `?`, `.`); una palabra sin signo se rechaza y se avisa, desde la casilla y desde `/lm info palabras`.
- **Límites:**
  - Las respuestas salen de una en una desde un temporizador, con al menos 1,5 segundos entre ellas: al acabar un combate no sale una ráfaga.
  - Quien pregunta dos veces en 30 segundos no recibe una segunda respuesta.
  - Lo que pasa de 20 por minuto espera; una pregunta que lleva más de 120 segundos esperando se descarta.
- **Combate de jefe:** entre `ENCOUNTER_START` y `ENCOUNTER_END` (o mientras `IsEncounterInProgress` lo diga). La respuesta sale 3 segundos después del final, por si el chat sigue bloqueado un momento.
- **Susurros ilegibles:** un susurro con valores secretos no se puede leer y no se contesta.
- **Duplicados:** un susurro solo le llega al oficial al que se envía, así que dos oficiales no pueden contestar la misma pregunta. Por eso no hay registro de presencia. La regla del «nombre más bajo» haría callar al oficial que recibió el susurro, mientras que el otro ni siquiera lo vio.
- **La prueba de la norma:** en `Info.lua`, todo envío al chat es un `WHISPER` justo debajo de la línea `policy: !info opt-in reply`. Ningún otro archivo que escuche susurros puede enviar nada al chat.

### Versiones mezcladas

- **Sesiones SK:** un cliente antiguo rechaza entero un `ls` con `m = "sk"` y no ve la tarjeta.
- **Oficial o maestro con una versión anterior:** reparte en el modo de antes. Si elige consejo, DKP o tiradas, SK sigue encendido para esta versión; si elige EPGP, gana EPGP porque su registro es más nuevo.
- **La lista:** las versiones anteriores la ignoran.
