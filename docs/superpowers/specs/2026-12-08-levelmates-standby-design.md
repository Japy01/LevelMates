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
