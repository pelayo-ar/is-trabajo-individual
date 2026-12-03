# Copias de seguridad y recuperación de la base de datos

## Política de copias

La política responde a las cinco preguntas del enunciado.

**Qué se copia.** La base de datos `servicedesk` completa: esquema, datos, rutinas, triggers y eventos. El volcado se realiza con `mariadb-dump --single-transaction --routines --triggers --events --no-tablespaces servicedesk`. No incluye `CREATE DATABASE`, para que la copia pueda restaurarse también en una base de prueba. No se copian el código de la aplicación (versionado en GitHub), el certificado TLS ni `/etc/servicedesk/servicedesk.env`, que contiene la contraseña de la base de datos y se gestiona aparte.

**Cuándo se copia.** Una vez al día, a las 03:00, mediante el timer `servicedesk-backup.timer` con `Persistent=true`. Si la máquina está apagada a esa hora, la copia se ejecuta al arrancar.

**Dónde se almacena.** En `/var/backups/servicedesk/`, con propietario `root` y modo `700`. Los ficheros tienen modo `600`, así que solo `root` puede leerlos.

**Cuántas copias se conservan.** Las 7 copias diarias más recientes. El script de retención elimina las más antiguas junto con su fichero `.sha256`. Las copias `previa_restauracion_*` no entran en la retención y se eliminan manualmente.

**Cómo se verifica una copia.** Cuatro niveles:

1. Integridad del fichero comprimido (`gzip -t`).
2. Huella SHA-256 generada en el momento de la copia (`sha256sum -c`).
3. Marca `Dump completed` al final del volcado, que indica que el proceso terminó.
4. Restauración completa en una base temporal (`servicedesk_verificacion`) y comparación del número de registros de cada tabla con la base original. La base temporal se elimina al terminar.

`verificar_copia.sh` automatiza estos pasos.

## Automatización

La copia se ejecuta con `servicedesk-backup.service`, de tipo `oneshot`, que lanza `backup_bd.sh` como `root`. Se usa `root` para conectar con MariaDB por el socket Unix, sin contraseña en el código. Es una excepción consciente: `servicedesk_app` no tiene permisos de volcado global ni de creación de bases. La unidad aplica `ProtectSystem=strict` (con escritura solo en `/var/backups/servicedesk`) y `NoNewPrivileges=true`.

`backup_bd.sh` escribe primero un fichero `.tmp` y lo renombra solo cuando la copia está completa. Si algo falla, el temporal se elimina.

Los scripts se instalan en `/usr/local/lib/servicedesk/backup/`, propiedad de `root`, para que el servicio no ejecute código del directorio personal. La instalación se realiza con `instalar_backup.sh`.

## Verificación de la copia

[Pegar aquí la salida completa de `verificar_copia.sh` sobre `servicedesk_20261203_101026.sql.gz`.]

```text
[VERIFICAR] Copia: /var/backups/servicedesk/servicedesk_20261203_101026.sql.gz
[VERIFICAR] OK integridad gzip
servicedesk_20261203_101026.sql.gz: OK
[VERIFICAR] OK SHA-256
[VERIFICAR] OK volcado completo
[VERIFICAR] OK restauración en servicedesk_verificacion
[VERIFICAR] OK usuarios: 3 registros
[VERIFICAR] OK incidencias: 7 registros
[VERIFICAR] OK comentarios: 7 registros
[VERIFICAR] Verificación terminada.
```

En la línea base de la práctica se anotaron 6 incidencias. La diferencia se produjo antes de la copia: la verificación compara la base original con la copia y ambas tienen 7 registros.

## Procedimiento de restauración

`restaurar_bd.sh <fichero>` realiza estos pasos:

1. Comprobación de la huella SHA-256 del fichero.
2. Confirmación explícita: el operador debe escribir `SI`.
3. Copia previa del estado actual en `previa_restauracion_<fecha>.sql.gz`, para poder deshacer la operación.
4. Restauración del volcado sobre `servicedesk`. El volcado incluye `DROP TABLE IF EXISTS`, así que sustituye las tablas actuales.

Durante la restauración la API se detiene (`systemctl stop servicedesk-api`) y se arranca de nuevo al terminar, para no servir datos a medio restaurar.

## RPO y RTO

**RPO (Recovery Point Objective).** 24 horas, porque la copia es diaria a las 03:00. En el peor caso se pierden los datos introducidos entre la copia y la incidencia, es decir, casi 24 horas.

**RTO (Recovery Time Objective).** [PENDIENTE: objetivo a definir en la Fase 13 (RPO/RTO) de la Parte 2.]

**RTO conseguido.** **1,876 s**, medidos desde que se para la API hasta la primera respuesta `200` de `/api/incidents`. Incluye la verificación de la huella, la copia previa, la restauración y el arranque de la API. No incluye la intervención humana, porque la confirmación `SI` se envió por tubería. El resultado corresponde a una base de 0,09 MB; con una base mayor el tiempo aumentaría.

## Prueba de recuperación

Sigue el procedimiento del enunciado: crear información, copiar, simular la pérdida, restaurar y comprobar.

| Paso | Acción | Resultado |
|---|---|---|
| 0 | Eliminación de marcadores previos | 0 registros |
| 1 | Inserción de `MARCADOR_FASE22` y copia `servicedesk_20261203_101026.sql.gz` | 1 registro |
| 2 | Borrado del marcador (simulación de pérdida) | 0 registros |
| 3 | Parada de la API, restauración y arranque, medidos hasta la respuesta `200` | RTO 1,876 s |
| 4 | Comprobación de la recuperación | 1 registro |

La copia usada se generó después de insertar el marcador, así que contiene el dato que se quiere recuperar. Un primer intento dejó dos marcadores por un error de asignación de variable; no se usa como medición.

## Evidencias para la entrega

- Salida de `systemctl status servicedesk-backup.service` tras una ejecución correcta.
- Salida de `journalctl -u servicedesk-backup.service`.
- Listado de `/var/backups/servicedesk/` con los `.sql.gz` y `.sha256`.
- Salida de `verificar_copia.sh`.
- Salida de la repetición limpia de la prueba de recuperación.
- Salida de `systemctl list-timers servicedesk-backup.timer`.

## Limitaciones

- La copia está en el mismo disco que la base de datos. Si se pierde el disco, se pierden las copias. Una copia externa queda fuera del alcance de esta fase.
- Las copias `previa_restauracion_*` no tienen retención automática.
- La restauración interrumpe el servicio mientras dura el proceso.