# USO_FASE_23: Continuidad y recuperación

> Documento privado. No forma parte de la entrega.
> Correspondencia: Parte 2, Fase 12 del enunciado (Continuidad y recuperación). Numeración global 23.

## 1. Requisitos del enunciado que cubre
- Prueba controlada de recuperación: crear información, copiar, perder, restaurar y comprobar.
- Documentar el procedimiento paso a paso.
- Fase 13 (global 24) define RPO y RTO; esta guía contiene su prueba real.

## 2. Objetivo y resultado esperado
Demostrar que la base `servicedesk` puede restaurarse desde una copia, con datos recuperados y medición de tiempos.

## 3. Dependencias
- Fase 11 (global 22): política de copias y `servicedesk-backup.timer` activos.
- Fase 4-11 operativas: API en `servicedesk-api`, MariaDB y Nginx.
- Comprobar antes: `sudo systemctl is-active mariadb servicedesk-api nginx`.

## 4. Requisitos y permisos
- Usuario `uo300233` con `sudo`.
- Cliente `mariadb` y `mariadb-dump` (MariaDB 11.8.6).
- Directorio de copias `/var/backups/servicedesk` (700, root).

## 5. Archivos implicados
| Ruta | Función |
|---|---|
| `/usr/local/lib/servicedesk/backup/backup_bd.sh` | Genera, verifica y aplica retención a la copia. |
| `servicedesk/systemd/servicedesk-backup.service` | Unidad oneshot que ejecuta el script como root. |
| `servicedesk/systemd/servicedesk-backup.timer` | Copia diaria a las 03:00 (`Persistent=true`). |
| `servicedesk/api/servicedesk_api/` | API que se usa para crear y borrar la incidencia de prueba. |
| `evidencias/fase23_*` | Salidas de la prueba. |

## 6. Variables de entorno
Ninguna nueva. La prueba usa `servicedesk_app` solo a través de la API. La restauración usa el administrador de MariaDB (`sudo mariadb`), nunca `servicedesk_app`.

## 7. Política de copias de seguridad
- **Qué se copia:** la base `servicedesk` completa (tablas, rutinas, triggers y eventos), sin `--databases`.
- **Cuándo:** diariamente a las 03:00. Si la VM está apagada, se ejecuta al arrancar.
- **Dónde:** `/var/backups/servicedesk/servicedesk_AAAAMMDD_HHMMSS.sql.gz`, con su `.sha256`.
- **Cuántas:** se conservan 7 copias (`DIAS_GUARDADAS=7`). La retención borra las más antiguas y afecta también a las copias manuales con el mismo patrón de nombre.
- **Cómo se verifica:** el script comprueba `gzip -t` y la marca `Dump completed` antes de renombrar el fichero, y genera el `.sha256`. Para verificar después: `sudo bash -c 'cd /var/backups/servicedesk && sha256sum -c FICHERO.sha256'`.
- **Limitaciones:** las copias están en el mismo disco que la base de datos, así que no protegen frente a la pérdida de la VM. El script no vuelve a comprobar el `.sha256`.

## 8. Objetivos aprobados
- **RPO = 24 h.** Garantizado por la copia diaria. Si la VM estuvo apagada a las 03:00, el RPO real puede superar 24 h, porque la siguiente copia se ejecuta al arrancar.
- **RTO = 30 min.** Incluye detección, decisión, restauración, arranque de la API y verificación.

## 9. Procedimiento de la prueba (paso a paso)
Ejecutar desde `~/is-trabajo-individual` en la VM.

1. **Estado previo.** `curl -sk https://127.0.0.1/health` debe devolver 200. Contar registros de `usuarios`, `incidencias` y `comentarios`.
2. **Copia manual de estado previo.** Crear la copia con el mismo comando que `backup_bd.sh`, verificar `gzip -t` y generar el `.sha256`.
3. **Datos de prueba.** Insertar una incidencia con título `RECUPERACION-...` y su comentario, con `sudo mariadb`. Anotar el ID.
4. **Copia tras crear los datos (B2).** Tomar la copia, anotar su hora y verificar el `.sha256`. Es la copia que se restaura.
5. **Pérdida.** Borrar la incidencia por la API (`DELETE /api/incidents/<id>`, 204). Confirmar `GET` con 404 y que el comentario ha desaparecido en cascada. Anotar la hora.
6. **Restauración.**
   - Parar la API: `sudo systemctl stop servicedesk-api`.
   - Restaurar: `sudo bash -c "zcat RUTA | mariadb servicedesk"`.
   - Arrancar la API: `sudo systemctl start servicedesk-api`.
   - Esperar a `/health` 200.
7. **Verificación.** `GET /api/incidents/<id>` debe devolver 200 con los datos originales. El comentario debe existir.
8. **Medición.** RTO = hora de `/health` 200 menos hora de la parada. RPO = hora de la pérdida menos hora de la copia.

Comandos clave:

```bash
sudo systemctl stop servicedesk-api
sudo bash -c "zcat /var/backups/servicedesk/RUTA.sql.gz | mariadb servicedesk"
sudo systemctl start servicedesk-api
until [ "$(curl -sk -o /dev/null -w '%{http_code}' https://127.0.0.1/health)" = "200" ]; do sleep 0.2; done
```

## 10. Resultados esperados
- Antes de la pérdida: los contadores incluyen la incidencia de prueba.
- Tras la restauración: la incidencia y el comentario vuelven con sus IDs y datos.
- RTO inferior a 30 min y RPO conforme a la copia usada.

## 11. Logs y diagnóstico
- Copias programadas: `sudo journalctl -u servicedesk-backup --no-pager | tail -n 20`.
- API: `sudo journalctl -u servicedesk-api -n 30`.
- Estado del timer: `sudo systemctl list-timers --all | grep backup`.

## 12. Errores habituales
- **`cd` a `/var/backups/servicedesk` falla con "Permission denied".** El directorio es 700 y root. Ejecutar dentro de `sudo bash -c '...'`.
- **La API no responde tras la restauración.** Revisar `journalctl` y que `/health` no esté devolviendo 503.
- **Faltan copias antiguas.** La retención borra las de más de 7 copias.

## 13. Limpieza y reversión
Las copias de la prueba (`servicedesk_B2_*`) se borran con la retención. Para conservarlas, copiarlas fuera de `/var/backups/servicedesk` antes de que se eliminen.

## 14. Riesgos y operaciones destructivas
- La restauración reemplaza la base completa por la copia. Cualquier dato creado después de la copia se pierde.
- No ejecutar la restauración con `servicedesk_app`.
- Antes de restaurar en producción, copiar el estado actual.

## 15. Evidencias para la memoria
- Salidas de `sha256sum -c` de las copias usadas.
- Horas de inicio y fin de la parada y del `/health` 200.
- Contadores antes y después.
- Respuesta de la API antes del borrado, tras el 404 y tras la restauración.

## 16. Evidencias descartadas
Las salidas `evidencias/fase23_bloqueD_*` de la primera ejecución son **inválidas**: la restauración usó una copia con los mismos datos que el estado previo, así que no demostraba recuperación. No se presentan como resultado.

## 17. Resultados de la prueba válida (2026-12-03)
- Copia B2: 13:50:38, `servicedesk_B2_20261203_135038.sql.gz`, `sha256` OK.
- Pérdida (DELETE 204, GET 404): 13:51:16.
- Parada de la API: 13:51:36,208. `/health` 200 y datos recuperados: 13:51:38,539.
- **RTO conseguido: 2,33 s** (cota ±0,2 s). Frente al objetivo de 30 min, cumple.
- **RPO conseguido: 38 s** (13:50:38 a 13:51:16). Es el valor de esta prueba manual, no de la política programada.

## 18. Limitaciones conocidas
- El RTO se midió con una base de pocos kilobytes. Con una base mayor habría que volver a medirlo.
- Las copias están en el mismo disco, sin copia externa.
- El `.sha256` no se revalida tras la generación.
- Con `Persistent=true`, el RPO puede superar 24 h si la VM estuvo apagada.
- Pendiente: prueba de restauración desde una copia programada (la del timer), no solo desde una manual.
