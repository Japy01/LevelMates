# Variantes de DKP: precio fijo, suma cero y bajada semanal — diseño

Proyecto 10, bloque 2. Fecha: 2026-12-07. Pedido por el usuario: "me gustaría que el addon tenga todas las opciones". El bloque 1 (EPGP, spec 2026-12-06) ya está hecho. Este bloque añade al modo DKP tres ajustes combinables. Después vendrán SR+ (bloque 3) y Suicide Kings con `!info` (bloque 4).

## Punto de partida

- El modo DKP actual es una **puja secreta**: hay puja mínima, el maestro comprueba el saldo menos lo ya pujado, avisa de "te han superado" y el saldo nunca baja de 0 (`LootSession.lua`, `LS.JudgeBid`).
- El libro DKP es `lk`. Es solo-añadir, lo escriben los oficiales y el saldo es la suma de los apuntes (`Loot.lua`).
- EPGP ya aporta dos piezas que aquí se reutilizan:
  - la **tabla de precios**: `EP.Price` y `EP.CostFor`, con la fórmula, los precios especiales `lgp` y el % del secundario;
  - el **inicio de semana**: `EP.WeekStart`, con el día de reinicio de `lre.wd` a la hora de `lre.rh` (07:00 UTC por defecto; se configura desde el 2026-12-07, ver la spec de EPGP).
- Restricciones de compatibilidad, aprendidas en EPGP:
  - Un cliente antiguo rechaza **el registro o mensaje entero** si un campo trae un valor que no conoce (`C.Validate`). Por eso no se tocan los esquemas de `lru`, `lrx` ni `lk`.
  - En los registros, los nombres `id`, `v`, `e` y `o` están reservados.

## Decisiones

1. **Ajustes del modo DKP, combinables**, en un registro nuevo, `lrd`. El usuario lo quiere «lo más configurable posible»: donde hay varias reglas razonables, cada una es una opción con un valor por defecto.

   | Ajuste | Valores | Por defecto |
   |---|---|---|
   | Cómo se reparte | `bid` (puja secreta) / `fixed` (precio fijo) | `bid` |
   | Precio fijo: quién gana | `balance` (más saldo) / `roll` (tirada entre los que pueden pagar) / `master` (lo decide el maestro) | `balance` |
   | El secundario paga (DKP) | 0–100 % del precio | 50 |
   | Suma cero | sí / no | no |
   | Suma cero: entre quién | `others` (los demás presentes) / `all` (todos, ganador incluido) / `askers` (los que lo pidieron y no ganaron) | `others` |
   | Bajada semanal | 0–100 % | 0 |

   Solo los ve y cambia un oficial, desde la página de Reglas, cuando el modo es DKP. El % del secundario de DKP es independiente del de EPGP.

2. **Precio fijo.** Quién gana es un ajuste: más saldo (por defecto), tirada o lo decide el maestro.
   - **Precio:** el de la tabla de EPGP (`EP.Price(item)`, fórmula con sus factores de ranura de `lgs` y precios especiales). Quien gana como secundario paga el % de DKP («el secundario paga»).
   - **Respuestas:** cada jugador responde principal, secundario o pasa.
   - **Orden en la ventana del maestro:**
     1. los de principal que pueden pagar, por saldo de mayor a menor;
     2. los de principal a los que no les llega, en gris;
     3. los de secundario que pueden pagar su precio;
     4. los de secundario a los que no les llega;
     5. los que no respondieron;
     6. los que pasan.

     A igual saldo, orden por nombre. Esto es con «más saldo». Con «tirada»: al pulsar Principal o Secundario en la tarjeta, el juego tira `/roll 100` y la respuesta lleva el número (`lb` con `v` y `m = 100`, que el esquema ya admite). Dentro de cada grupo de la lista, los que pueden pagar van primero y luego los demás, por tirada de mayor a menor. Con «lo decide el maestro»: se mantienen los grupos de la lista, ordenados por nombre, y el maestro elige.
   - **Asignar:** el maestro asigna con un clic; el coste viene puesto y se puede cambiar. El saldo nunca baja de 0 (la comprobación de siempre).
   - **Precio desconocido:** si no se sabe el precio, hay que escribirlo, igual que en EPGP. Un 0 escrito da el objeto gratis.
   - **Mensaje de sesión:** la sesión viaja con `ls.m = "dkpfix"`. Un cliente antiguo rechaza ese mensaje y no ve la tarjeta, así que en precio fijo toda la banda necesita la versión nueva. Se documenta.
   - **Tarjeta del jugador:** «Principal (56 DKP)», «Secundario (28 DKP)» y «Pasa».

3. **Suma cero: lo pagado se reparte entre los demás presentes.**
   - **Cuándo:** al asignar con coste mayor que 0 en DKP, tanto con puja como con precio fijo.
   - **Entre quiénes** (ajuste):
     - `others`, por defecto: los presentes del grupo en ese momento (`LR.GroupNames()`) menos el ganador;
     - `all`: los presentes, ganador incluido;
     - `askers`: los que respondieron principal o secundario a ese objeto en la sesión y no ganaron. Sin sesión, como `others`.
   - **Cuánto a cada uno:** la parte entera; el resto va de 1 en 1 a los primeros por orden alfabético, para que la suma sea exactamente el coste.
   - **Cómo se apunta:**
     - Cada parte es un apunte `lk` normal de tipo `adj`, sin `f`: se encuentra por su id determinista (abajo), no apunta al gasto. Así la comprobación de «ya devuelto» de un cliente antiguo (cualquier apunte con `f` igual al gasto) no toma una parte por la devolución, y un oficial con una versión anterior aún puede cancelar. Los clientes antiguos los suman bien.
     - El id de cada parte es `LT.OperationId("zs:" .. idDelGasto, nombre)`, así un reintento no las repite.
   - **Cancelar o corregir** la asignación devuelve el gasto (como hoy) y además deshace cada parte con un `refund`.
   - **Nadie con quien repartir:** si no queda nadie, no se reparte nada.
   - **EPGP:** no tiene suma cero.

4. **Bajada semanal en DKP, como apuntes por persona.**
   - **Cálculo:** a cada persona con saldo positivo **en el momento del reinicio** se le apunta un `adj` de `-floor(saldo en el reinicio × % / 100)`; si sale 0, no se apunta nada. No es un registro que multiplica, como en EPGP, porque así los clientes antiguos ven bien los saldos.
   - **Saldo en el reinicio** (corregido el 2026-12-07, igual que EPGP coloca su bajada en el reinicio): la suma de los apuntes de esa persona escritos antes del inicio de la semana (`v` < inicio). Lo ganado después del reinicio no se rebaja, aunque el oficial pulse el jueves. Los apuntes de la bajada de una semana anterior cuentan aunque se escribieran después de este reinicio (una bajada aplicada o completada tarde es de su semana): se reconocen por su id (la marca `ldd` de una semana anterior y la persona), y así el recorte sale del saldo ya rebajado y no es demasiado grande. El recorte nunca pasa del saldo actual, para que nadie baje de 0 (quien gastó después del reinicio se queda en 0).
   - **Ids:** cada apunte tiene el id `LT.OperationId("dkpdecay:" .. inicioDeSemana, nombre)`. Si dos oficiales la aplican, cada persona recibe un único apunte: el segundo ve que ya existe y no lo escribe.
   - **Marca de semana:** un registro `ldd` (id `"d" .. inicioDeSemana`, campos `at` y `x`) marca la semana como hecha. Se escribe antes que los apuntes, y cualquier oficial puede rescribir esa marca.
   - **Bajada a medias se completa** (corregido el 2026-12-07): si la marca ya está pero faltan apuntes (el cliente que la aplicó se cortó a medias), otro clic escribe solo los que faltan, con el % de la marca, sin duplicar ninguno (los ids son deterministas). Solo devuelve «ya aplicada» si están la marca y todos los apuntes debidos, o no se debe nada. `DR.DecayPending(inicio)` dice a quién le falta su apunte.
   - **Aviso:** el mismo tipo de aviso que EPGP (Aplicar, Más tarde, Esta semana no). Lo ven los oficiales, en modo DKP, con bajada > 0 y fuera de instancias, una vez por sesión y semana, mientras falte la marca de la semana.
   - **Reinicio:** el mismo que EPGP (`lre.wd` y `lre.rh`). La página de Reglas muestra también en la columna de DKP la fila «Reinicio» (regiones EU y US, día y hora UTC).
   - **En la página de Reglas:** botón «Aplicar bajada ahora» y la línea de estado. Con la marca puesta dice «aplicada por X (fecha)»; si además faltan apuntes, «aplicada por X (fecha), faltan N apuntes» y el botón sigue activo para completarla.

## Registros

- **`lrd`** (board, solo oficiales, vida 365 d, `writerOwns`), id `rules`:

  | Campo | Contenido |
  |---|---|
  | `pr` | `bid` o `fixed` |
  | `fw` | precio fijo, quién gana: `balance`, `roll` o `master` |
  | `os` | % que paga el secundario en DKP, 0–100 |
  | `zs` | suma cero, 0 o 1 |
  | `zw` | suma cero, entre quién: `others`, `all` o `askers` |
  | `dc` | bajada, 0–100 |

- **`ldd`** (board, solo oficiales, vida 365 d), id `"d" .. inicioDeSemana`, campos `at` (inicio de la semana) y `x` (%). El `may` deja a cualquier oficial rescribirla, para que las copias converjan.
- **`ls.m`** admite `dkpfix`.
- Las partes de la suma cero y los apuntes de la bajada son registros `lk` de tipo `adj` (ya existentes), sin `f`, con ids deterministas: una parte se encuentra por su id (`LT.OperationId("zs:" .. idDelGasto, nombre)`).

## Pantallas

- **Reglas, columna DKP** (a la derecha, donde está la de EPGP; solo una de las dos se ve a la vez):
  - «Cómo se reparte», con un desplegable puja / precio fijo;
  - «Quién gana» (más saldo / tirada / el maestro) y «El secundario paga (%)», visibles con precio fijo;
  - casilla «Suma cero» y «Entre quién» (los demás / todos / los que lo pidieron);
  - bajada semanal (%) y el reinicio (región, día y hora);
  - «Aplicar bajada ahora» y su estado.

  El resumen lo dice en frases, por ejemplo: «DKP a precio fijo (tabla de precios EPGP), suma cero, −10 % cada miércoles».
- **Tarjeta:** en `dkpfix`, botones con precio en DKP. En puja, la de siempre.
- **Ventana del maestro:** en `dkpfix`, el orden de la decisión 2, el coste ya puesto y los que no pueden pagar en gris. En puja, la de siempre.
- **Saldos e historial:** sin cambios. Las partes de la suma cero y la bajada aparecen como ajustes con su motivo («Suma cero · [objeto]», «Bajada semanal del 10 %»).

## Fuera de alcance

Subasta abierta, Vickrey, topes de puntos, suma cero en EPGP y deshacer una bajada DKP (se corrige con ajustes manuales).

## Pruebas

Con el simulador:

- **Reglas:** valores por defecto, solo oficiales, el resumen.
- **Precio fijo:** la sesión sale con `dkpfix`, la tarjeta muestra los precios, la ventana sigue el orden de la decisión 2 en las tres reglas (más saldo, tirada con su número y el maestro), los que no pueden pagar van detrás, el coste viene puesto, se asigna y se descuenta, y un precio desconocido obliga a escribirlo.
- **Suma cero:** el reparto exacto con el resto por orden alfabético, las tres opciones de «entre quién», nadie con quien repartir, sin duplicar al reintentar, cancelar o corregir deshace las partes, y funciona con puja y con precio fijo.
- **Bajada:**
  - el apunte por persona y el redondeo;
  - lo ganado después del reinicio no se rebaja; quien gastó después del reinicio no baja de 0; la bajada de la semana anterior aplicada tarde sí cuenta en el saldo del reinicio;
  - una semana a medias (marca y solo algunos apuntes) se completa con otro clic sin duplicados, con el % de la marca, y la página de Reglas lo dice;
  - una sola por semana aunque la pulsen dos oficiales;
  - el aviso (Aplicar, Más tarde, Esta semana no), que no sale en EPGP ni dentro de instancias;
  - un miembro no puede aplicarla.
- **Página de Reglas:** la columna DKP, guardar y el estado de la bajada.
- **Textos:** en los dos idiomas.
- **Red:** suma cero y bajada convergen entre dos oficiales y un miembro que entra tarde.

En el juego: una banda en precio fijo con suma cero, y la bajada de esa semana.
