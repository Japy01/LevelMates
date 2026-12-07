# SR+: reserva suave con bonus por constancia — diseño

Proyecto 10, bloque 3. Fecha: 2026-12-07. Pedido por el usuario: "me gustaría que el addon tenga todas las opciones" y "lo queremos lo más configurable posible". Los bloques 1 (EPGP) y 2 (variantes de DKP) ya están hechos. Después vendrá el bloque 4 (Suicide Kings y `!info`).

## Punto de partida

- **Ya hay reserva suave** (spec 2026-10-16, decisión 6; `Loot.lua`):
  - un oficial abre la ronda de la noche, en el registro `lro`, que caduca a las 8 h;
  - cada jugador reserva lo suyo, en el registro `lr` (su id sale de su nombre y del objeto), o un oficial pega una lista, en `lrl`;
  - hay un límite de reservas por persona;
  - cuando cae un objeto, la tarjeta muestra quién lo reservó y entre ellos decide una tirada.
- **Las reservas caducan a las 8 horas**: no queda historia de semanas anteriores.
- **Restricciones aprendidas en los bloques 1 y 2:**
  - un cliente antiguo rechaza el registro o mensaje entero si trae un campo o un valor que no conoce;
  - los nombres `id`, `v`, `e` y `o` están reservados;
  - un registro que pueden escribir dos oficiales con el mismo id necesita un `may` para que las copias converjan;
  - los ids de operación tienen que ser deterministas.

## Decisiones

Revisión del 2026-12-07, tras compararlo con Gargul (softres.it) y CLM: tiradas verificadas, historial al cierre de la ronda, y las opciones `switch`, `grace`, `spend` y `tie`. `lsr`, `lrh` y `lsu` no se han publicado todavía, así que sus campos aún pueden cambiar.

Segunda revisión del 2026-12-07, tras la revisión final del bloque: las reservas van ligadas a la asistencia y al cierre (solo los del grupo, hora del cierre compartida en `llk`, una reserva posterior no cuenta), la tirada verificada es la primera línea desde que se ofrece el objeto (las de más se marcan), el reinicio del bonus tiene su propio registro (`lsw`), el gasto se apunta al entregar (también por botín maestro), el desempate se tira en el chat, el consejo ve las marcas (`lqv`) y con `week` solo cuenta la primera ronda de cada persona en la semana. Ningún registro o mensaje publicado cambia.

1. **SR+: cada vez que reservas el mismo objeto sin que te lo den, tu tirada por él suma un bonus.** Todo se configura en la página de Reglas, en un registro nuevo, `lsr`:

   | Ajuste | Valores | Por defecto |
   |---|---|---|
   | SR+ activado | sí / no | no |
   | Bonus por vez | 1–100 | 10 |
   | Tope del bonus | 0 (sin tope) – 500 | 50 |
   | Qué cuenta como «una vez» | `week` (cada semana, desde el reinicio, con el mismo día y hora que EPGP: `EP.WeekStart`) / `round` (cada ronda de reservas) | `week` |
   | Qué rompe la cuenta | `switch` (reservar otro objeto en su lugar) / `lose` (ir a una banda sin reservarlo) / `keep` (nada) | `switch` |
   | Ausencias seguidas permitidas (con `switch` y `lose`) | 0–20 | 3 |
   | El bonus se gasta al tirar | sí / no | no |
   | Empate en el total | `reroll` (los empatados vuelven a tirar) / `bonus` (gana el bonus más alto, luego la tirada) | `reroll` |

   SR+ va con los modos de tirada y de consejo; con DKP o EPGP no se aplica (fuera de alcance).

2. **El historial lo apuntan los oficiales, al cierre de la ronda.**
   - **El cierre** (*lock*) de una ronda es lo primero que ocurra de: la primera sesión de botín abierta con la ronda abierta (la del maestro, o una que oye un oficial del grupo), o un oficial que cierra la ronda.
   - **Qué se apunta:** en ese momento, el cliente de cada oficial escribe, **solo para los miembros de su grupo**, un `lrh` por cada reserva que cuenta (ver abajo; propia o de una lista de oficial), y un `lrh` con objeto 0 («estaba, sin reservar nada») por cada miembro del grupo sin reservas que cuenten. Quien reservó y no está en el grupo no recibe nada (no fue a la banda). Un cierre fuera de un grupo (cerrar la ronda lejos de la banda) no escribe nada. Una vez por ronda en cada cliente de oficial; los ids son deterministas, así que varios oficiales convergen.
   - **Qué reserva cuenta:** una dentro del límite de su persona y hecha **en el cierre o antes** (la revisión del `lr` o del `lrl` ≤ la hora del cierre). Una reserva posterior se sigue viendo como reserva, pero no da prioridad SR+ ni bonus: ni en la ventana del maestro, ni en «Tirar (+N)» de la tarjeta, ni en la columna de Reservas, ni en la tooltip, ni en el historial. Mientras la ronda no se ha cerrado cuentan todas las que están dentro del límite.
   - **La hora del cierre es compartida:** un registro nuevo, `llk` (id sacado de la apertura de la ronda), con la hora del cierre; lo escribe el primer oficial que cierra, y cualquier oficial puede sustituirlo **solo por una hora anterior** (`may` con los datos nuevos), así que todas las copias acaban en el cierre más temprano. Si a un oficial le llega una copia con una hora anterior pero una revisión más vieja (que la regla de «gana la más nueva» rechazaría), la vuelve a escribir con su hora y una revisión nueva. Un oficial que cierra tarde (entró después del primer botín) usa la hora del `llk` si la tiene, no «ahora». Cada cliente, también el de un miembro, que no puede escribir `llk`, apunta además cuándo vio el cierre, y usa la más temprana de las dos.
   - **Antes del cierre**, reservar y quitar no escribe nada; **después**, nada más se apunta esa ronda (quitar una reserva no borra lo apuntado). **Una ronda que caduca sin sesión de botín ni cierre** no deja historial; cerrar la ronda también es un cierre.
   - **Por qué así:** cuenta lo que estaba reservado cuando empezó el reparto, no lo que se movió por el camino, y un jugador no puede inflarse el bonus.
   - **El id es determinista** (persona, objeto y periodo). Si lo escriben dos oficiales, queda uno; su `may` deja que un oficial sustituya la copia de otro, solo con los mismos datos.
   - **Periodo:** con `week`, la semana en que se abrió la ronda; con `round`, la apertura de la ronda (la revisión de su registro, igual en todos los clientes). Cada entrada lleva también su ronda (`rd`, la apertura).
   - **Varias rondas en una semana** (con `week`): cuentan, para cada persona, solo las entradas de la **primera ronda** en que se cerró con ella esa semana; así hay un solo juego de objetos por persona y semana (reservar otra cosa en una segunda ronda no suma ni rompe). Con `week`, la ronda entra en el id de la entrada, así que dos rondas de la misma semana escriben entradas distintas; una entrada sin ronda cuenta como de la primera.
   - **Vida:** la de una asignación (`AWARD_LIFE`, 180 días): así el bonus no resucita cuando caduca la asignación que lo reinició. Al calcular también se ignoran los periodos más viejos que eso.

3. **El bonus se calcula, no se guarda.** Para la persona P y el objeto I:
   - **Desde cuándo:** solo cuentan los periodos que empezaron después de la última vez que P consiguió I, y, con «se gasta al tirar», después de la última tirada de P con su bonus por I (`lsu`, ver la decisión 4), la ganara o no. «Consiguió I» es lo más reciente de: una asignación viva de I a P (`la`, ni cancelada ni corregida) y una victoria (`lsw`, abajo) no retirada. Como de `la` solo se pasan las 500 más nuevas a quien entra tarde, el reinicio no puede depender solo de `la`: **toda asignación** (`LT.Award`, en el cliente de un oficial, sea a mano o por el maestro despojador) de I a alguien con historial SR+ de I (o con una reserva de I que cuenta) escribe un `lsw` con id determinista (persona, objeto y asignación). Al cancelar o corregir la asignación se vuelve a escribir con `x = 1` (retirada), aunque ese cliente no tuviera el `lsw`; una copia sin `x` nunca deshace la retirada, y un `lsw` cuya asignación está aquí cancelada o corregida tampoco cuenta.
   - **Qué periodos:** solo los anteriores al actual (el de esta noche no da bonus todavía) y no más viejos que la vida del historial.
   - **Con `keep`:** se cuentan todos los periodos de P con I.
   - **Con `switch` y `lose`:** solo la racha final, del más nuevo hacia atrás, por los periodos en que hubo banda (cualquier `lrh` del periodo):
     - un periodo con I suma una vez;
     - con `switch`, la rompe un periodo en que P reservó otro objeto y no I; estar sin reservar nada (objeto 0) no la rompe;
     - con `lose`, la rompe cualquier periodo en que P estaba (cualquier `lrh` suyo, también el 0) sin I;
     - un periodo sin ningún `lrh` de P es una ausencia: más de `grace` ausencias seguidas la rompen.
   - **Bonus:** `min(tope, bonus por vez × vueltas)`; con tope 0, sin tope.
   - **Es igual en todos los clientes:** solo depende de registros sincronizados.
   - **Se guarda en caché** (como las cuentas de EPGP): el historial, las últimas asignaciones, victorias y tiradas gastadas se leen una vez, y cada bonus también, hasta que cambia un registro de botín (`LM_LOOT_CHANGED`, que se oye antes que nadie), cambia la hermandad o pasa un minuto (las semanas y la vida del historial se mueven con el reloj).
   - **Si cambia el reinicio** (día u hora de EPGP), las semanas de SR+ se mueven con él: una banda puede caer en otra semana y un bonus puede cambiar; el aviso de «reinicio cambiado» lo dice.

4. **Al caer un objeto reservado:**
   - **Tarjeta del jugador:** quien lo reservó ve «Tirar (+20)». La tirada es la del juego (`/roll 100`), una por objeto; la respuesta lleva el número (`lb` con `r = "roll"`, `v` y `m`, que ya existen).
   - **Ventana del maestro:** los que lo reservaron van primero, ordenados por tirada más bonus, con los números visibles («63 + 20 = 83»); las tiradas que el maestro vio van antes que las que no (decisión 7). El maestro asigna con un clic.
   - **Empate en el total:** con `reroll`, se marca a los empatados en cabeza («empate: que vuelvan a tirar»); la sesión del maestro guarda el empate, y la **siguiente línea de tirada** (`/roll 100`) de cada empatado vista **después de marcarse el empate** es su tirada de desempate, que se ve («desempate: 55») y ordena a los empatados. Mientras alguno no ha tirado, o si vuelven a empatar (otra vuelta entre ellos), siguen marcados: **no hay ganador automático sin el desempate** (el maestro puede asignar igualmente). Una línea anterior al empate, de alguien que no está empatado o con `bonus` no es desempate (cuenta como una tirada más). Con `bonus`, gana el bonus más alto y luego la tirada más alta.
   - **Al entregarse el objeto** (desde «Dar» o desde la entrega del botín maestro, cuando el juego confirma a quién fue), el cliente del maestro apunta quién tiró con su bonus (`lsu`: cada uno de los que lo reservaron, con una reserva que cuenta, y respondieron con una tirada de 100 en esa sesión, verificada o no: una tirada sin verificar también jugó su oportunidad), lo gane o no. Se apunta siempre; solo cuenta con «se gasta al tirar». Hace falta un cliente de oficial: el del maestro lo es siempre, porque la ventana del maestro solo se abre a oficiales (un maestro que no es oficial no abre sesión, así que no hay tiradas que apuntar).
   - **Si nadie lo reservó**, se reparte con el modo de siempre.
   - **El bonus que cuenta** es el que calcula el maestro. El de la tarjeta es informativo.

5. **Visible en más sitios:**
   - en la vista de Reservas, una columna con el bonus de cada reserva;
   - en la tooltip del objeto, «Tu bonus SR+: +20» si tienes bonus por él;
   - en el resumen de reglas, en frases (cada opción).

6. **Versiones antiguas:** ven las reservas como siempre, ignoran `lsr`, `lrh`, `lsu`, `lsw`, `llk` y `lqv` y tiran sin bonus. El bonus y la verificación solo los aplica la ventana del maestro con la versión nueva. Se documenta.

7. **Tiradas verificadas** (toda tirada que ordena la ventana del maestro, no solo las de SR+: modo tirada, SR+, DKP a precio fijo decidido por tirada):
   - el cliente del maestro guarda, mientras dura su sesión, las líneas de tirada del juego que ve (`RANDOM_ROLL_RESULT` en `CHAT_MSG_SYSTEM`: nombre, número, rango), numeradas en el orden en que llegan (las 30 últimas por nombre);
   - **tiene que probar la tirada de ESTA respuesta:** por cada nombre, objeto de la sesión y rango (1-100 en SR+, 1-m en general) solo cuenta **la primera línea** de ese rango vista **después de ofrecerse el objeto** (al abrir la sesión o al añadirlo) que no se haya llevado otro objeto, y como mucho 60 s después de la primera respuesta de ese rango para ese objeto; la respuesta está verificada si su número es el de esa línea. La ventana empieza en la oferta, no en cada respuesta: volver a responder no la reinicia, y se compara con la misma línea. Así, tirar varias veces y responder con la mejor, o responder un número inventado y tirar hasta que salga, no queda verificado;
   - una respuesta sin línea todavía espera a la suya (sin verificar mientras tanto);
   - **varias tiradas:** las líneas del mismo rango que siguen a la primera se cuentan y marcan la respuesta («×3», con la tooltip «tiró varias veces por este objeto: solo cuenta la primera tirada desde que se ofreció»); lo verificado sigue siendo la primera línea;
   - una tirada sin verificar se ve, marcada («63?», con la tooltip «tirada no vista por el maestro»), y va detrás de las verificadas de su grupo;
   - **el consejo ve las mismas marcas:** junto al `lq` (que no cambia), el maestro manda a cada miembro del consejo un mensaje nuevo, `lqv` (los clientes antiguos lo ignoran): por objeto, los nombres con tirada sin verificar, las tiradas contadas («×3») y los desempates de un empate SR+ (`u = "nombre:ok:tiradas:desempates;…"`). La ventana del consejo enseña las mismas marcas y el mismo orden que la del maestro; si las marcas desaparecen, un `lqv` vacío las borra; solo cuenta el `lqv` del maestro de la sesión;
   - no cambia ningún mensaje publicado (`lb`, `lq`, `ls` siguen igual).

## Registros

- **`lsr`** (board, solo oficiales, vida 365 d, `writerOwns`), id `rules`:

  | Campo | Contenido |
  |---|---|
  | `on` | 0 o 1 |
  | `bp` | bonus por vez |
  | `cap` | tope |
  | `per` | `week` o `round` |
  | `miss` | `switch`, `lose` o `keep` |
  | `gr` | ausencias seguidas permitidas |
  | `sp` | 0 o 1: se gasta al tirar |
  | `tie` | `reroll` o `bonus` |

- **`lrh`** (board, solo oficiales, vida 180 d): un registro por persona, objeto, periodo y (con `week`) ronda, escrito al cierre de la ronda. Campos `n` (nombre), `i` (objeto; 0: estaba sin reservar nada), `pd` (periodo) y `rd` (la apertura de la ronda). Id determinista; `may` para oficiales con los mismos datos.
- **`llk`** (board, solo oficiales, vida la de una ronda, 8 h): el cierre de una ronda. Campos `at` (la hora del cierre, la más temprana que conoce el oficial) y `r` (la apertura de la ronda, de la que sale el id). Id determinista; `may` para oficiales, solo con la misma ronda y una hora igual o anterior.
- **`lsu`** (board, solo oficiales, vida 180 d): alguien tiró con su bonus por un objeto en una sesión. Campos `n`, `i`, `s` (la sesión) y `at` (cuándo). Id determinista (persona, objeto y sesión); `may` para oficiales con los mismos datos.
- **`lsw`** (board, solo oficiales, vida 180 d): P consiguió I con una asignación. Campos `n`, `i`, `a` (el id de la asignación), `at` (cuándo) y `x` (1: asignación cancelada o corregida, ya no reinicia). Id determinista (persona, objeto y asignación); `may` para oficiales con los mismos `n`, `i` y `a`, y nunca para quitar una retirada.
- **`lqv`** (mensaje nuevo, susurro del maestro al consejo): `s` (sesión), `i` (objeto), `u` (las marcas). No es un registro.
- **Respuesta con tirada:** `lb` con `r = "roll"`, `v` y `m`, que ya existen; sin campos nuevos en mensajes existentes.

## Fuera de alcance

Importar desde softres.it, bonus por clase o rol, y SR+ con DKP o EPGP a la vez.

## Pruebas

Con el simulador:

- **Reglas:** valores por defecto, solo oficiales, cada opción y el resumen.
- **Historial:** se escribe al cierre (primera sesión de botín, sesión oída por un oficial o cierre de la ronda), solo dentro del límite y solo para los del grupo, el objeto 0 para quien estaba sin reservas; un cierre fuera de un grupo no escribe nada; antes del cierre no se escribe nada y después tampoco; sin cierre no hay historial; un miembro no puede; dos oficiales dejan una sola copia.
- **Cierre compartido:** `llk` converge en la hora más temprana; un oficial que cierra tarde usa esa hora; una reserva posterior al cierre se ve pero no cuenta para SR+ (ventana, tarjeta, Reservas, tooltip).
- **Cálculo del bonus:**
  - `week` y `round`; con `week` y varias rondas en una semana, solo la primera ronda de cada persona;
  - `switch`, `lose` y `keep`, con ausencias dentro y fuera de `grace`;
  - el tope;
  - una asignación lo reinicia, pero no si está cancelada o corregida; el `lsw` lo reinicia aunque la asignación ya no esté (fuera de las 500 más nuevas);
  - «se gasta al tirar» con `lsu`;
  - el periodo actual no cuenta, ni los más viejos que la vida del historial.
- **Tiradas verificadas:** una tirada falsificada sin línea no se verifica; la primera línea tras la oferta la verifica (antes o después de la respuesta); una línea de otro rango no, ni una anterior a la oferta; cada línea, un objeto; la mejor de tres no se verifica; responder primero y tirar hasta acertar tampoco (la ventana es la de la primera respuesta); las tiradas de más se marcan «×N».
- **Tarjeta y ventana:** «Tirar (+N)», el orden por total con los números, las sin verificar detrás, los dos desempates (con `reroll`, la tirada de desempate de cada empatado, varias vueltas si vuelven a empatar, sin ganador hasta que todos tiran), `lsu` al entregar (desde «Dar» y desde el botín maestro).
- **Vistas:** la columna en Reservas y la tooltip.
- **Textos:** en los dos idiomas.
- **Red:** dos oficiales cierran la ronda a la vez, una tirada gastada, y un miembro que entra tarde calculan el mismo bonus.

En el juego: tres semanas reservando lo mismo, y comprobar el bonus, que se reinicia al conseguirlo, que reservar tras el primer botín no cuenta y que una tirada escrita a mano sale «63?».
