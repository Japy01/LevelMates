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
