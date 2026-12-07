# EPGP: esfuerzo y botín con bajada semanal — diseño

Proyecto 10. Fecha: 2026-12-06. Pedido por el usuario: "tenemos que poner en marcha el sistema de DKP/EPGP", "busca addons que ya estén funcionando y mira cómo van", "me gustaría que el addon tenga todas las opciones". Se añaden al botín de banda (spec 2026-10-16) cuatro bloques, cada uno con su spec, plan y pruebas:

1. **EPGP** (este documento).
2. Variantes de DKP: precio fijo, suma cero y bajada opcional. Reutilizan la bajada y los precios de EPGP.
3. SR+: reserva suave con bonus por semana reservando lo mismo.
4. Suicide Kings y consulta de puntos por susurro (`!info`).

GDKP queda fuera: está prohibido en los reinos EU/NA de Forever.

## Lo que se ha mirado (2026-12-06)

- **CEPGP y EPGP Classic** guardan EP y GP en las notas de oficial, que en Forever no se pueden escribir desde un addon. Además, ninguno tiene versión para Forever. No se pueden portar tal cual.
- **CLM** (Core Loot Manager, v5.9.0, 2026-11-28) hace DKP, EPGP y SK sobre un libro de apuntes solo-añadir, escrito por oficiales y ordenado por (hora, autor, contador), con la bajada como una entrada más. Es la misma arquitectura que nuestro libro `lk`. Su código detecta el cliente Forever (corregido el 2026-12-07: antes aquí ponía que no tenía versión para Forever), pero en diciembre de 2026 su lista de jefes de Forever estaba vacía. Se lee para entenderlo; no se copia código.
- **En Forever** ofrecen EPGP ForeverGuild+ y, sin verificar, GuildOS. Gargul y RCLootCouncil tienen versión Forever, pero no llevan puntos de hermandad.
- **Lo que gusta de EPGP**: la bajada castiga acumular y es difícil de manipular. **Lo que no gusta**: hay que poner precio a cada objeto, y la gente pasa de mejoras pequeñas para guardar prioridad. La fórmula de precios con excepciones responde a la primera queja.

Las restricciones de Forever son las de la spec 2026-10-16:

- Hermandad bloqueada (11) dentro de instancias.
- Mensajes perdidos durante el combate de jefe.
- Registro de combate cerrado.
- `C_PartyInfo.GetLootMethod`.
- Valores secretos por `ns.Plain` y `ns.Same`.

EPGP no añade mensajes nuevos dentro de la instancia: va por la sesión de grupo que ya existe (`ls`, `lb`, `lw`).

## Decisiones

1. **Un libro propio, `le`, aparte del DKP.** Los puntos DKP no se convierten en EP/GP. Reutilizar `lk` con un campo nuevo haría que un cliente antiguo sumara los EP a su saldo DKP; un tipo nuevo lo ignora quien no lo conoce. Cambiar de modo no borra ningún libro; solo se apunta en `le` mientras el modo es `epgp`.
2. **Gana el PR, con respuesta.** Cada jugador responde principal, secundario o pasa. La ventana del maestro ordena así:
   - los de principal, por PR;
   - los de secundario, por PR;
   - los que no respondieron;
   - los que pasan.

   El maestro asigna con un clic (decisión 9 de la spec de botín: nada sale sin clic). El que gana con secundario paga un porcentaje del precio.
3. **PR = EP ÷ (GP + GP base).** El GP base (100 por defecto) evita que un recién llegado con 0 GP se ponga primero de golpe. Con EP mínimo > 0, quien no llega va detrás de los que sí llegan, dentro de su misma respuesta.
4. **Precio por fórmula, con excepciones.**
   - Fórmula: `GP = 4,83 × 2^(nivel/26 + calidad − 4) × factor de ranura`, redondeado al entero.
   - Factores:

     | Factor | Ranuras |
     |---|---|
     | 2 | dos manos |
     | 1,5 | una mano y mano derecha |
     | 1 | cabeza, pecho y piernas |
     | 0,75 | hombros, manos, cintura, pies y abalorio |
     | 0,5 | muñecas, cuello, capa, anillo, mano izquierda, sostenible, escudo, distancia, arrojadiza y reliquia |
     | sin precio | camisa, tabardo y objetos que no se equipan |

   - **Los factores se pueden cambiar** (añadido el 2026-12-07, como en CEPGP). Los oficiales los editan por grupo de ranuras, en tanto por ciento entero (200 = ×2), en el registro `lgs`. Los grupos y sus valores por defecto son la tabla de arriba: `h2` dos manos 200, `h1` una mano y mano derecha 150, `big` cabeza, pecho, toga y piernas 100, `mid` hombros, manos, cintura y pies 75, `trk` abalorio 75, `sml` muñecas, cuello, capa y anillo 50, `off` mano izquierda y sostenible 50, `shd` escudo 50, `rng` distancia, arrojadiza y reliquia 50. Con los valores por defecto los precios no cambian. `EP.FormulaPrice` usa los factores guardados, así que también los usa el precio fijo de DKP.

   - Ejemplos con la fórmula: un épico de nivel 66 sale a 56 GP a dos manos, 28 en cabeza y 14 en anillo; un azul de nivel 63 en cabeza, a 13. Con GP base 100, una pieza encarece la prioridad lo justo para que el reparto rote sin hundir a nadie.
   - Los oficiales fijan precios especiales por objeto (registro `lgp`), que mandan sobre la fórmula.
   - Si el cliente aún no tiene el nivel del objeto, el precio es «desconocido» y el maestro lo escribe. Nunca se inventa.
5. **Bajada semanal pulsada por un oficial, con aviso.**
   - El día del reinicio, por defecto el miércoles de EU, a los oficiales les sale un aviso con «Aplicar» y «Esta semana no».
   - **El reinicio se configura** (día y hora UTC, de 0 a 23; por defecto miércoles a las 07:00 UTC, el de EU). La semana empieza ese día a esa hora (`EP.WeekStart` usa `EP.Rules().resetHour`; `EP.RESET_HOUR = 7` queda como valor por defecto). Es la misma semana para la bajada de EPGP, la bajada de DKP y la «semana» de SR+. Añadido el 2026-12-07: EU y US reinician a horas distintas, y una hermandad US con el reinicio fijo de EU partiría su semana a media banda.
   - «Aplicar» escribe un apunte `decay` cuyo id sale de la semana (`EP.OperationId("decay:" .. inicio de la semana, "*")`): aunque dos oficiales lo pulsen, cuenta uno.
   - «Esta semana no» solo calla el aviso en ese cliente.
   - Si nadie aplica la bajada, el aviso vuelve al entrar hasta que se aplique o se descarte esa semana.
   - En Reglas hay además «Aplicar bajada ahora».
6. **Cálculo determinista.**
   - Todos los clientes ordenan los apuntes `le` por (hora, id) y los recorren: la hora de un apunte es su `at` si lo tiene y si no su `v`; una bajada lleva en `at` el reinicio de su semana, y una devolución la hora del apunte que deshace.
   - Una devolución con `at` va justo detrás de su original: a igual hora se ordena por el id del original (el de la devolución es su `f`) y después del original; el resto, por su propio id. Es un orden total, el mismo en todos los clientes.
   - `ep`, `gp`, `adj` y `refund` suman al jugador; `decay` multiplica el EP y el GP de todos por (1 − %).
   - El EP y el GP nunca bajan de 0.
   - Se guarda con decimales, se muestra con uno y el PR con dos.
   - Con una bajada del 10 %, un apunte de hace 365 días (la vida del registro) pesa un 0,4 %, así que su caducidad no descuadra los saldos de forma apreciable.
7. **Devoluciones automáticas.** Cancelar o corregir una asignación (`LT.Cancel`, `LT.Correct`) escribe un `refund` que apunta al `gp` original, una sola vez por apunte, como `LT.Refund`.
   - **Una devolución se coloca en la hora del original** (corregido el 2026-12-07, como las entradas que anulan otra en CLM). Antes se colocaba en la hora del clic y devolvía el importe entero aunque una bajada lo hubiera encogido: +100 EP, bajada del 10 % y devolución daba 90 − 100, que el suelo dejaba en 0, pero con más EP de otros apuntes se llevaba 10 de más. Ahora el `refund` lleva `at` = el `v` del original y se recorre justo detrás de él, antes de las bajadas posteriores: las bajadas se aplican al neto (0) y un apunte posterior cuenta entero. En el historial la devolución aparece junto a su original.
8. **Todo se ajusta desde la interfaz.** Las reglas de EPGP se cambian en la página de Reglas, no por comandos. Van en un registro propio, `lre`, como se hizo con `lrx`, para que los clientes anteriores sigan leyendo las reglas base. El propio modo EPGP también va ahí (ver *Registros*).

## Registros

- **`le`** (board, solo oficiales, vida 365 d, `relayMax` 5000, retenido dentro de instancias como `lk`):

  | Campo | Contenido |
  |---|---|
  | `w` | quién; `*` en la bajada |
  | `k` | `ep`, `gp`, `adj`, `refund` o `decay` |
  | `ep` | ±EP, entero |
  | `gp` | ±GP, entero |
  | `x` | % de la bajada, de 1 a 100 |
  | `r` | motivo |
  | `i` | objeto |
  | `g` | banda |
  | `f` | apunte al que deshace |
  | `s` | respuesta: `main` u `os` |
  | `at` | en la bajada: el reinicio de su semana (hora del servidor); ordena la bajada y forma su id. En la devolución: la hora (`v`) del apunte que deshace; la ordena justo detrás de él |

  Obligatorios: `k` y `r`, además de `w` salvo en `decay`. EP y GP se llaman `ep` y `gp`, no `e` y `p`: un registro viaja en una tabla plana junto a su `id`, `v` y `e` (caducidad).

  Los EP automáticos de jefe y de asistencia usan el mismo `OperationId` que hoy usa `lk` para no apuntarse dos veces.
- **`lgp`** (board, solo oficiales, vida 365 d): una excepción de precio. El id sale del objeto; campos `i` (objeto) y `p` (GP). Un oficial la quita con el borrado normal del tablón.
- **`lgs`** (board, solo oficiales, vida 365 d, `writerOwns`), id `slots`: los factores de ranura de la fórmula, un campo por grupo (`h2`, `h1`, `big`, `mid`, `trk`, `sml`, `off`, `shd`, `rng`), cada uno un entero de 0 a 1000 (tanto por ciento; 200 = ×2). Sin registro, los de la decisión 4. Se escriben los nueve a la vez.
- **`lre`** (board, solo oficiales, vida 365 d, `writerOwns`), id `rules`:

  | Campo | Regla | Por defecto |
  |---|---|---|
  | `dc` | bajada (%) | 10 |
  | `bg` | GP base | 100 |
  | `os` | % que paga el secundario | 50 |
  | `me` | EP mínimo | 0 |
  | `wd` | día del reinicio (1 domingo … 7 sábado) | 4, miércoles |
  | `rh` | hora del reinicio, UTC (0–23) | 7 |
  | `on` | modo EPGP activo (0 o 1) | 0 |

- **El modo EPGP no va en `lru.md`.** `C.Validate` rechaza el registro entero cuando un campo trae un valor que no conoce. Un `md = "epgp"` haría que los clientes antiguos dejaran de recibir también los puntos de jefe y asistencia y la puja mínima. Por eso:
  - `lre` lleva además `on` (0 o 1): con `on = 1` el modo es EPGP, mande lo que mande `lru.md`;
  - al pasar a EPGP, `lru.md` conserva el modo anterior y lo vuelve a ser al quitar EPGP;
  - un oficial con un cliente antiguo seguiría viendo el modo anterior, y si dirige la banda apuntaría DKP. El aviso de versión nueva (`Version.lua`) basta. Se documenta en el README: los oficiales tienen que actualizar.
- **`ls`** (abrir sesión) admite `m = "epgp"`. Un cliente antiguo rechaza ese mensaje entero y no ve la tarjeta: en modo EPGP, todos los de la banda tienen que llevar la versión nueva. Se documenta en el README junto al aviso a los oficiales.
- **`lb`** (respuesta en la sesión): en modo `epgp` los botones envían `main`, `os` o `pass`, ya admitidos por el esquema. No hace falta tipo nuevo.

## Pantallas

- **Reglas** (Hermandad → Botín → Reglas): con el modo EPGP aparece su sección.
  - Bajada %, GP base, % del secundario, EP mínimo y el reinicio, en una fila: «Reinicio» con un desplegable de regiones («EU: miércoles 07:00 UTC», que pone `wd` 4 y `rh` 7; «US: martes 15:00 UTC», que pone `wd` 3 y `rh` 15), el desplegable del día para un día propio (el botón de región dice entonces «Personalizado») y una casilla con la hora (0–23, UTC). La misma fila sale en la columna de DKP y en la de SR+ (con «una vez» = semana); las tres escriben en `lre`.
  - **Precios especiales**: mayús+clic en un objeto, su GP y «Quitar»; al lado, el precio que daría la fórmula.
  - «Factores de ranura…»: abre una ventanita con una casilla numérica por grupo (en %), «Por defecto» (rellena las casillas, sin guardar), «Guardar» y «Cerrar». Solo oficiales (la columna de EPGP ya es solo suya).
  - El resumen lleva una línea con los factores solo si alguno no es el de por defecto: «Factores de ranura propios (100 es x1): Distancia, arrojadiza, reliquia 100.». La misma línea sale en el resumen de DKP a precio fijo, que usa la misma tabla.
  - «Aplicar bajada ahora»: desactivado con «aplicada por X el día Y» si ya está la de esa semana.
  - Todos leen el resumen: «EPGP: −10 % cada miércoles, GP base 100, el secundario paga 50 %». Si la hora no es las 07:00, el resumen la dice: «cada martes a las 15:00 UTC» (también en los resúmenes de DKP y SR+).
- **Saldos**: en modo EPGP las columnas son EP · GP · PR · último apunte, ordenadas por PR.
  - Clic en un nombre: su historial, bajadas incluidas, con el EP y el GP que quedaron tras cada apunte.
  - Los oficiales tienen el apunte manual con EP y/o GP y motivo, a uno o a todo el grupo presente.
  - «Copiar saldos para Discord» sale con EP, GP y PR.
- **Tarjeta del jugador**: el precio del objeto y tres botones, «Principal (100 GP)», «Secundario (50 GP)» y «Pasa».
- **Ventana del maestro**:
  - Candidatos en el orden de la decisión 2, con PR, +1, deseo y lo que lleva en esa ranura.
  - El coste ya viene puesto según la respuesta y se puede cambiar.
  - «Asignar» registra la asignación (`la`) y el apunte `gp`.
- **Tooltip de objeto**: «GP: 100 (secundario 50)» cuando el modo es EPGP y el objeto tiene precio.
- **Aviso de bajada**: un aviso del addon (el mismo sistema de avisos que ya existe) a los oficiales, el día del reinicio y al entrar, mientras la semana siga pendiente.

## Casos difíciles

- **Orden de los apuntes**: el tablón fecha cada registro con la hora del servidor (`GetServerTime`), la misma para todos los clientes; dos apuntes del mismo segundo se ordenan por id. Una bajada no se coloca en la hora del clic, sino en el **reinicio de su semana** (campo `at`): lo apuntado antes del reinicio se rebaja y lo de después no, aunque el oficial pulse el jueves. Si dos oficiales aplican la misma semana sin verse, las dos copias tienen el mismo id y el mismo `at`, así que todos los clientes calculan lo mismo; además, la copia más reciente de una bajada sustituye a la otra (cualquier oficial puede), y el tablón acaba con una sola.
- **Reinicio cambiado a media semana** (día u hora): la numeración de semanas se mueve y puede permitir una segunda bajada esa semana. Se avisa en la página de Reglas al cambiar el día o la hora.
- **Cliente que llega tarde**: recibe el libro completo por la sincronización de siempre y recalcula. Hasta tenerlo, sus saldos pueden ser parciales, igual que con DKP.
- **El maestro no es oficial**: igual que hoy, solo apunta el líder de banda si es oficial (CHANGELOG 0.8.0). Si no, la asignación sale y un oficial apunta el GP a mano.
- **Objeto sin precio** (camisa, tabardo o nivel desconocido): la tarjeta no muestra GP y el maestro escribe el coste. Con 0, se asigna sin apunte `gp`.
- **Empate de PR**: decide el mayor EP. Si sigue el empate, el nombre por orden alfabético, solo para que el orden sea estable; el maestro elige.

## Fuera de alcance (de este bloque)

- EP para suplentes (*standby*).
- Unir los EP/GP de los alts a su main.
- Importar puntos de otros addons.
- Tope de EP o de GP.
- Bajada automática sin clic.
- Variantes de DKP, SR+, SK y `!info`: son los bloques 2 a 4.

## Pruebas

Con el simulador (`tests/*.test.lua`, fengari) y la red simulada (`tests/*.net.mjs`):

- Fórmula de GP:
  - valores de referencia por ranura y calidad;
  - el redondeo;
  - precio desconocido sin nivel;
  - las excepciones `lgp` mandan;
  - los factores de ranura: por defecto los precios no cambian (56/28/14/13); cambiar `rng` cambia el precio de un objeto a distancia y nada más; un miembro no puede escribir `lgs` y su registro se rechaza;
  - el porcentaje del secundario.
- Cálculo:
  - la suma de EP y de GP;
  - la bajada en orden: un apunte antes y otro después de una bajada dan saldos distintos y correctos;
  - nunca por debajo de 0;
  - PR con GP base;
  - EP mínimo;
  - el desempate.
- Bajada:
  - el id por semana;
  - la semana con otra hora de reinicio (martes a las 15:00 UTC: el martes a las 07:00 aún es la semana anterior) y el resumen con la hora;
  - el desplegable de regiones pone día y hora;
  - dos oficiales que la aplican escriben un único apunte;
  - el aviso sale el día del reinicio y vuelve al entrar;
  - «Esta semana no» lo calla;
  - un no oficial no puede aplicarla.
- Permisos: solo los oficiales escriben `le`, `lgp`, `lgs` y `lre`; un apunte de un no oficial se rechaza.
- Devoluciones: cancelar o corregir una asignación devuelve el GP una vez; una devolución tras una bajada deja el neto en 0 (+100 EP, bajada del 10 % la semana siguiente, devolución → 0) y un apunte posterior cuenta entero; con varios apuntes del mismo segundo la devolución va justo detrás de su original.
- Sesión:
  - en modo `epgp` la tarjeta muestra precio y los tres botones;
  - la ventana ordena por respuesta y PR;
  - «Asignar» escribe `la` y `gp` con el coste de su respuesta.
- Compatibilidad: un cliente que no conoce `le` ni `lre` sigue con sus saldos DKP y sus reglas intactos; las reglas base (`lru`) que escribe un cliente nuevo en modo EPGP las sigue aceptando `C.Validate` con el esquema antiguo.
- Vistas:
  - Reglas (edición y resumen);
  - Saldos en modo EPGP;
  - historial con bajadas;
  - copia para Discord.
- Red: dos oficiales y un miembro; apuntes y bajada convergen en los tres, también para quien entra tarde.
- Textos: claves en `esES` y `enUS`. `tests/policy.test.mjs` sigue en verde: nada sale al chat sin clic.

En el juego, cuando abran las bandas (9 de diciembre de 2026): una banda real con botín maestro en modo EPGP, con los EP de jefe y asistencia, un reparto con principal y secundario, y la bajada de esa semana. Hasta entonces no se dice que esté probado en el juego.
