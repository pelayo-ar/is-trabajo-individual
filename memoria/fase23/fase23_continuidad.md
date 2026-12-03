## Continuidad y recuperación

### Política de copias de seguridad
La copia se genera mediante `mariadb-dump` con una única transacción, de modo que la API sigue funcionando durante el volcado. El fichero comprimido se verifica con `gzip -t` y con la marca de fin del volcado antes de renombrarlo a su nombre definitivo. Se genera un `.sha256` junto a cada copia. Se conservan las 7 copias más recientes.

Una copia diaria a las 03:00 (servicedesk-backup.timer) fija el RPO objetivo en 24 horas. El timer está configurado con `Persistent=true`, de modo que si la máquina estaba apagada a esa hora, la copia se ejecuta en el siguiente arranque.

### Objetivos
- **RPO objetivo: 24 h.** Pérdida máxima aceptada de datos.
- **RTO objetivo: 30 min.** Tiempo máximo para recuperar el servicio.

### Prueba de recuperación
1. Se creó una incidencia de prueba y su comentario.
2. Se generó una copia tras crear los datos.
3. Se borró la incidencia mediante la API (204) y se confirmó que ya no existía (404).
4. Se detuvo la API, se restauró la copia con el administrador de MariaDB y se arrancó la API.
5. La incidencia y su comentario se recuperaron con sus datos originales.

### Resultados
| Medida | Objetivo | Conseguido |
|---|---|---|
| RTO | 30 min | 2,33 s |
| RPO | 24 h | 38 s (prueba manual) |

El RTO conseguido corresponde a una base de pocos kilobytes, por lo que no es representativo de una base mayor. El RPO conseguido corresponde a la copia manual, no a la programada.

### Limitaciones
- Las copias se almacenan en el mismo disco que la base de datos y no protegen frente a la pérdida de la máquina.
- La verificación del `.sha256` se hace en el momento de generar la copia, no después.
- Un apagado a la hora programada puede hacer que el RPO real supere 24 h.
- La prueba de restauración se hizo con una copia manual; queda pendiente una prueba con una copia del timer.
