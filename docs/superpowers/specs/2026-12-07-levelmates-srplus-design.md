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

1. **SR+: cada vez que reservas el mismo objeto sin que te lo den, tu tirada por él suma un bonus.** Todo se configura en la página de Reglas, en un registro nuevo, `lsr`:

   | Ajuste | Valores | Por defecto |
   |---|---|---|
   | SR+ activado | sí / no | no |
   | Bonus por vez | 1–100 | 10 |
   | Tope del bonus | 0 (sin tope) – 500 | 50 |
   | Qué cuenta como «una vez» | `week` (cada semana, desde el reinicio, con el mismo día y hora que EPGP: `EP.WeekStart`) / `round` (cada ronda de reservas) | `week` |
   | Si una vez no reservas ese objeto | `lose` (se pierde el bonus) / `keep` (se conserva) | `lose` |

2. **El historial lo apuntan los oficiales, no cada jugador.**
   - **Qué se apunta:** mientras hay ronda abierta, cualquier oficial conectado que ve una reserva (propia de un jugador, o de una lista de oficial) escribe un registro `lrh` con el nombre, el objeto y el periodo.
   - **El id es determinista** (persona, objeto y periodo). Si lo escriben dos oficiales, queda uno; su `may` deja que un oficial sustituya la copia de otro, para que converjan.
   - **Por qué así:** un jugador no puede inflarse el bonus, y no hace falta que nadie cierre la ronda.
   - **Periodo:**
     - con `week`, el inicio de la semana;
     - con `round`, un identificador de la ronda, que sale del registro de ronda (el que la abrió y cuándo). El plan elige cuál, siempre que sea igual para todos los clientes.
   - **Vida:** 365 días.
   - **Quitar una reserva** no borra el historial de ese periodo: reservar cuenta aunque luego se retire.

3. **El bonus se calcula, no se guarda.** Para la persona P y el objeto I:
   - **Desde cuándo:** solo cuentan los periodos posteriores a la última asignación viva de I a P (las asignaciones `la` que no estén canceladas ni corregidas).
   - **Qué periodos:** solo los anteriores al actual; el de esta noche no da bonus todavía.
   - **Con `keep`:** se cuentan todos los periodos de P con I.
   - **Con `lose`:** solo la racha final de periodos seguidos. Una vez es «seguida» si en cada periodo en que hubo reservas de alguien (cualquier `lrh` de ese periodo), P reservó I. Un periodo en el que nadie reservó nada (no hubo banda) no rompe la racha.
   - **Bonus:** `min(tope, bonus por vez × vueltas)`; con tope 0, sin tope.
   - **Es igual en todos los clientes:** solo depende de registros sincronizados.

4. **Al caer un objeto reservado:**
   - **Tarjeta del jugador:** quien lo reservó ve «Tirar (+20)». La tirada es la del juego (`/roll 100`); la respuesta lleva el número.
   - **Ventana del maestro:** los que lo reservaron van primero, ordenados por tirada más bonus, con los números visibles («63 + 20 = 83»). El maestro asigna con un clic. A igual total, decide la tirada más alta y luego el nombre.
   - **Si nadie lo reservó**, se reparte con el modo de siempre.
   - **El bonus que cuenta** es el que calcula el maestro. El de la tarjeta es informativo, aunque coincidirá si los dos tienen los mismos registros.

5. **Visible en más sitios:**
   - en la vista de Reservas, una columna con el bonus de cada reserva;
   - en la tooltip del objeto, «Tu bonus SR+: +20» si tienes bonus por él;
   - en el resumen de reglas, en frases.

6. **Versiones antiguas:** ven las reservas como siempre, ignoran `lsr` y `lrh` y tiran sin bonus. El bonus solo lo aplica la ventana del maestro con la versión nueva. Se documenta.

## Registros

- **`lsr`** (board, solo oficiales, vida 365 d, `writerOwns`), id `rules`:

  | Campo | Contenido |
  |---|---|
  | `on` | 0 o 1 |
  | `bp` | bonus por vez |
  | `cap` | tope |
  | `per` | `week` o `round` |
  | `miss` | `lose` o `keep` |

- **`lrh`** (board, solo oficiales, vida 365 d): un registro por persona, objeto y periodo. Campos `n` (nombre), `i` (objeto) y `pd` (periodo). Id determinista; `may` para oficiales.
- **Respuesta con tirada:** el plan elige cómo viaja (por ejemplo, `lb` con `r = "roll"`, `v` y `m`, que ya existen), sin campos nuevos en mensajes existentes.

## Fuera de alcance

Importar desde softres.it, bonus por clase o rol, y SR+ con DKP o EPGP a la vez.

## Pruebas

Con el simulador:

- **Reglas:** valores por defecto, solo oficiales, el resumen.
- **Historial:** un oficial lo apunta al ver una reserva y una lista; un miembro no puede; dos oficiales dejan una sola copia; retirar una reserva no lo borra.
- **Cálculo del bonus:**
  - `week` y `round`;
  - `lose` y `keep`, incluido un periodo sin banda que no rompe la racha;
  - el tope;
  - una asignación lo reinicia, pero no si está cancelada;
  - el periodo actual no cuenta.
- **Tarjeta y ventana:** «Tirar (+N)», el orden por total con los números, el desempate.
- **Vistas:** la columna en Reservas y la tooltip.
- **Textos:** en los dos idiomas.
- **Red:** dos oficiales y un miembro que entra tarde calculan el mismo bonus.

En el juego: tres semanas reservando lo mismo, y comprobar el bonus y que se reinicia al conseguirlo.
