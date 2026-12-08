# EP y puntos para suplentes (*standby*) — diseño

Proyecto 10, bloque 5. Fecha: 2026-12-08. Pedido por el usuario ("sí" a añadir EP para suplentes; "lo más configurable posible"). En la comparación con los addons de referencia salió que es lo primero que piden las hermandades: EPGP-Classic tiene `extras_p` al 100 % por defecto y CLM tiene `autoAwardIncludeBench`. Diseño aprobado en la conversación ("ok").

## Punto de partida

- **Puntos automáticos:** el líder de banda que es oficial apunta por cada jefe muerto los puntos de las reglas a los presentes del grupo, y la asistencia al cerrar la banda (`LootRaid.lua`: `awardOnce`, `retryAwards`).
  - Si el líder no es oficial, se lo delega a un oficial con `dka` (DKP) o `dke` (EP).
  - El libro se elige en el momento de matar al jefe (`award.ledger`).
- **El suplente** espera fuera de la banda, conectado y listo para entrar: no está en el grupo. Hoy no recibe nada.
- **Restricciones de siempre:**
  - no se tocan esquemas publicados (`lru`, `lrx`, `lk`, `la`, `dka`, `dke`, `dkk`…); lo nuevo, en tipos nuevos;
  - ningún campo se llama `id`, `v`, `e` u `o`;
  - ids deterministas y `may`;
  - `ns.Say` sin `%` suelto;
  - textos en los dos idiomas;
  - nada sale al chat sin un clic, salvo opciones que active un oficial y vayan desactivadas por defecto (como `!info`).

## Decisiones

1. **La lista de suplentes es de la banda abierta.** Vive junto a la banda, en `ns.char.lootRaid.bench`, en el cliente del líder o del oficial que la lleva. Se pierde al cerrar la banda, como los presentes.
   - **Quién apunta:**
     - **Un oficial a mano**, desde Hermandad → Botín, en una vista «Suplentes» o en el menú de la banda: añadir por nombre (con autocompletado de la hermandad), quitar y vaciar.
     - **Por susurro, opcional:** un miembro de la hermandad susurra `!suplente` (palabra configurable) a un oficial con la opción activada, y queda apuntado en la banda abierta de ese oficial. `!nosuplente` lo quita. Es una opción personal del oficial, desactivada por defecto, y responde por susurro «Apuntado como suplente de [banda]» con los mismos límites que `!info`.
   - **Nadie puede estar en el grupo y en la lista a la vez:** al entrar en el grupo, sale de la lista solo.
2. **Lo que reciben** (ajustes en un registro nuevo, `lsb`, en la página de Reglas, visibles en EPGP y en DKP):

   | Ajuste | Valores | Por defecto |
   |---|---|---|
   | Puntos para suplentes | sí / no | sí |
   | % por jefe | 0–100 | 100 |
   | % por asistencia | 0–100 | 100 |
   | En qué libro | `ep` (solo EPGP) / `both` (EPGP y DKP) | `both` |
   | Exigir estar conectado | sí / no: al matar al jefe, el suplente apuntado tiene que estar conectado en la hermandad | sí |

   El % se aplica a los puntos de la regla y se redondea hacia abajo; si sale 0, no se apunta nada.
3. **Cómo se apuntan:**
   - **Momento:** con cada jefe muerto y al cerrar la banda, a la vez que los puntos de los presentes y en el mismo libro, que se elige en el momento de matar al jefe.
   - **Id:** cada suplente recibe su apunte con un id de operación distinto del de los presentes: `operationId(banda, jefe) .. ":bench"`. Así un reintento no lo repite y no choca con su apunte si luego entra en el grupo.
   - **Motivo:** «Suplente · [jefe]» y «Suplente · asistencia [banda]».
   - **Si alguien pasa de suplente a presente en la misma banda:** cobra como presente desde ese jefe y como suplente en los anteriores. Nunca cobra las dos cosas por el mismo jefe.
4. **Líder que no es oficial (delegación):** los suplentes viajan en un mensaje nuevo, `dkb`. Lleva el mismo esquema que `dka`, con el libro, porque `dka` y `dke` no se pueden tocar. Un cliente antiguo lo ignora y no confirma, y la ronda de reintentos llega a un oficial con la versión nueva.
5. **Pantallas:**
   - **Vista «Suplentes» de la banda abierta:** nombre, desde cuándo y lo que lleva cobrado esta noche. Los miembros la ven sin poder editarla.
   - **Columna de la página de Reglas** con los ajustes, más el interruptor personal de `!suplente` junto al de `!info`.
   - **Resumen en frases:** «Los suplentes cobran el 100 % de los puntos por jefe y de asistencia, en EPGP y DKP, si están conectados».
   - **Exportaciones:** la exportación de la noche y la copia para Discord marcan a los suplentes.
6. **SK y SR+:** los suplentes no cambian la lista SK ni el historial de SR+, porque no estaban en la banda.

## Fuera de alcance

- Turnos de banca rotativos o automáticos.
- Suplentes en varias bandas a la vez.
- Puntos por tiempo de espera, por minutos en vez de por jefe.

## Pruebas

- **Lista:** añadir y quitar a mano; `!suplente` y `!nosuplente` con la opción activada y desactivada (solo gente de la hermandad, límites); al entrar en el grupo sale de la lista; se borra al cerrar la banda.
- **Puntos:**
  - el % por jefe y por asistencia, con redondeo hacia abajo y 0 sin apunte;
  - EPGP y DKP según el ajuste del libro;
  - exigir conexión;
  - id propio sin duplicados al reintentar;
  - de suplente a presente sin cobrar dos veces;
  - la delegación por `dkb` cuando el líder no es oficial (prueba de red).
- **Pantallas:** la vista, la columna de Reglas, el resumen y la exportación.
- **Norma de no hablar en el chat:** la excepción de `!suplente`, marcada igual que la de `!info`.
- **Textos:** en los dos idiomas.

## Decisiones de implementación

1. **Archivos y registros.** La lista y las reglas viven en `Standby.lua` (registro `lsb`: `on`, `bp`, `ap`, `lg`, `ol`); los apuntes los escribe `LootRaid.lua`, junto a los de los presentes. La lista se guarda en `ns.char.lootRaid.bench` como `{ since, by }` por nombre (`by`: `hand` o `whisper`). Con las reglas por defecto (sí, 100 %, 100 %, EPGP y DKP, conectados) una hermandad que actualiza no paga nada nuevo hasta que alguien apunta un suplente.
2. **La confirmación de `dkb` es un mensaje nuevo, `dkbk`** (el mismo esquema que `dkk`). Un `dkk` lleva la banda y el jefe, los mismos que la petición de los presentes: si confirmara también a los suplentes, el `dkk` de un oficial antiguo por los presentes borraría la petición de los suplentes sin que nadie los hubiera apuntado. `dkb` lleva el esquema de `dka` más `l` (`ep` o `dkp`).
3. **En qué modos cobran.** Solo en EPGP (libro EP) y en DKP (libro DKP, si el ajuste es «EPGP y DKP»), que son los modos donde se ve la sección. En consejo, tiradas y SK los presentes siguen recibiendo los puntos DKP de jefe como antes, pero los suplentes no reciben nada: un oficial no vería allí el ajuste que lo decide.
4. **Qué lista paga.** La del cliente que escribe los puntos de los presentes: el del líder de banda (que los delega con `dkb` si no es oficial). Por eso pueden cambiarla un oficial o el líder de la banda aunque no sea oficial (su cliente lleva la banda que paga), y el líder, sea oficial o no, abre y cierra la banda desde el botón de Hermandad > Botín y con `/lm banda` (antes solo los oficiales): la asistencia se apunta al cerrar mientras aún dirige la banda; un grupo que se deshace la cierra sin asistencia, como antes. Un oficial que lleva una lista en una banda que no dirige ve en la vista que solo cobra la lista del líder, y por susurro no apunta a nadie: contesta «Solo cuenta la lista del líder de la banda: pídeselo a [líder]» (sin el nombre si no se puede leer).
5. **Añadir sin banda abierta.** A mano, la abre (como `/lm banda`). Por susurro, solo si el oficial está en un grupo de banda; si no, contesta «No tengo ninguna banda abierta». Una banda abierta fuera de la instancia toma el nombre de la instancia al matar al primer jefe (antes se quedaba con el de la zona); afecta también al motivo de la asistencia de los presentes, para bien.
6. **Nombres.** Solo gente de la hermandad, también a mano; como mucho 40 (lo que cabe en el `n` de un `dka`). Se guarda la grafía de la lista de la hermandad (`ns.ShortName` del nombre completo, con apellido en Forever); da igual mayúsculas o minúsculas, y el principio de un nombre lo completa si solo hay uno que empiece así. No había ningún ayudante de autocompletado en el addon, así que es una caja de nombre con esa ayuda, sin desplegable.
7. **Conectado.** Cuenta como conectado quien el addon ha oído hace poco (`R.mates`) o quien la lista de la hermandad da como conectado (`R.GuildMembers`, que se lee de nuevo con los eventos de presencia y como mucho cada 60 s). Si al matar al jefe la lista no se puede leer (vacía o secreta), no se descarta a nadie: los nombres se comprobaron al apuntarlos y una lista ilegible no prueba que nadie esté desconectado (como hace la capa de mensajes).
8. **La asistencia de los suplentes.** Al cerrar la banda, cobran el % de asistencia los que siguen en la lista (ni presentes ni en el grupo), con la conexión comprobada en ese momento. A quien se quitó antes de cerrar no le toca asistencia de suplente. Quien entró en el grupo después del último jefe sale de la lista y, como antes con los presentes, no cobra asistencia.
9. **Nunca las dos cosas por el mismo jefe.** Al matar a un jefe, la lista pierde a quien está en el grupo y, además, el reparto de suplentes excluye a los presentes de esa operación aunque su nombre siguiera en la lista. En la asistencia se excluye a todos los presentes de la noche.
10. **Motivos y cómo se reconocen.** «Suplente · [jefe]» y «Suplente · asistencia [banda] [fecha]» (la fecha, como la asistencia de los presentes); en inglés, «Bench · …». La vista, lo cobrado esta noche y la copia de la noche reconocen un apunte de suplente por esa marca en cualquiera de los dos idiomas (`SB.MARKS`), porque el id de operación es un resumen que no se puede leer al revés. Por eso un ajuste a mano cuyo motivo empiece por esa marca sale como apunte de suplente en las vistas (los saldos no cambian). Lo cobrado se lee de los libros una vez por cambio (`LM_LOOT_CHANGED`), no en cada redibujado.
11. **Vista de los miembros.** La lista solo existe en el cliente que lleva la banda; en los demás la vista enseña, sacado del libro, quién cobró como suplente en la última banda con apuntes de suplente (nombre, desde su primer apunte, lo cobrado), sin acciones.
12. **Exportaciones.** `/lm raidexport` ya incluye los apuntes DKP, y los de suplente salen con su motivo «Suplente · …»; los apuntes EP siguen sin exportarse (la exportación es del libro DKP y de las asignaciones, como antes). La copia de la noche (vista Historial) añade una línea «Suplentes: Ana +10, Luis +10 EP». La vista Suplentes tiene su propia copia para Discord.
13. **Palabras de `!suplente`.** Las de entrar son configurables (por defecto `!suplente !bench`) con la regla del signo de `!info`; las de salir son las mismas con «no» detrás del signo (`!nosuplente !nobench`) salvo que el oficial ponga las suyas con `/lm suplente salir <palabras>`. La página solo tiene la caja de las de entrar (no hay sitio para dos). Si una palabra estuviera en las dos listas, la de suplente gana.
14. **La cola compartida con `!info`.** Se reutiliza la de `Info.lua`, que ahora guarda de qué tipo es cada respuesta: el ritmo de 1,5 s, las 20 por minuto, la espera en combate y los dos minutos como mucho son de las dos a la vez. La regla de una vez cada 30 s por persona va por persona y respuesta, para que un cambio de opinión (`!suplente` y luego `!nosuplente`) siempre se conteste; la respuesta dice el estado en el momento de salir. Apuntar o quitar se hace al momento aunque la respuesta espere. Si el oficial apaga la opción con respuestas en cola, no salen.
15. **Norma del chat.** Una segunda marca, `policy: !suplente opt-in reply`, vale solo en `Info.lua` y solo encima de un `WHISPER`; `Standby.lua` no puede mandar nada al chat. `tests/policy_bench.test.mjs` (añadido a `tests/run-all.mjs`) rompe cada condición y comprueba que el addon sin la marca falla.
16. **Página de Reglas.** La sección va en la columna derecha desde y −326 (debajo de las filas de precios especiales de EPGP, que llegan hasta y −322), con dos ajustes por fila (x 470/580 y 640/760); los detalles se ocultan con la opción apagada; el panel mide 440 de alto para contenerla. Las etiquetas son cortas para caber antes de sus controles («Responder !suplente», «Parte por jefe», «Parte de asistencia»; el porcentaje lo explica la ayuda). El interruptor de `!suplente` va en una fila nueva debajo de la de `!info` (y −242, x 134–464) y, para los oficiales, el resumen baja a y −276.
17. **Delegación.** El oficial que recibe un `dkb` comprueba con sus reglas que los puntos son el % redondeado y que el libro lo permite; los nombres tienen que ser de la hermandad, y el remitente (el líder, que está en la banda) no puede estar entre ellos. El grupo tal como está cuando llega la petición no rechaza ningún nombre: el líder los eligió al matar al jefe, y la petición suele llegar después (al salir de la instancia), cuando un suplente puede haber entrado o un presente salido. En `dka`/`dke` un nombre presente vale si está en la banda del oficial o es de la hermandad (acepta un apellido: un espacio). Si el oficial no está en la banda del remitente, la petición sigue pasando por la revisión (`/lm dkpreview`), porque nada prueba que dirija una banda. Una petición que nadie acepta en 7 días (por el reloj del servidor) se abandona con un aviso al líder, de cualquier tipo (`dka`, `dke`, `dkb`); las guardadas antes empiezan a contar al verse.
18. **Prueba de red.** El oficial «antiguo» se simula quitando los esquemas `dkb` y `dkbk` de su cliente (un mensaje de tipo desconocido se descarta, como en una versión anterior): la herramienta `tools/old-release.mjs` ya no puede preparar una versión publicada con el `Sync.lua` de ahora.
