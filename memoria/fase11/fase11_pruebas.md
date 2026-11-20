# Fase 11: Pruebas

## Pruebas funcionales

Se ha diseñado un script (`servicedesk/pruebas/pruebas_fase11.sh`) que ejecuta el ciclo completo de una incidencia a través de Nginx en HTTPS: creación, consulta, modificación, adición de un comentario y listado de comentarios. Cada prueba compara el código HTTP obtenido con el esperado y guarda las cabeceras y el cuerpo de la respuesta.

Resultado: las cinco pruebas funcionales devuelven los códigos esperados (201, 200, 200, 201 y 200).

## Pruebas de integración (Web → API → BD)

Comprobamos la cadena completa:

1. La página de la interfaz web responde a través de Nginx (HTTP 200).
2. Sus recursos estáticos también llegan a través de Nginx (HTTP 200).
3. La API responde al cliente web a través de Nginx (HTTP 200).
4. La incidencia creada por la API consta en la base de datos MariaDB.

## Pruebas de borrado

Tras eliminar la incidencia, la API devuelve 404 al consultarla y al listar sus comentarios. Así comprobamos que el borrado en cascada definido en el esquema (`ON DELETE CASCADE`) elimina los comentarios.

## Pruebas de recuperación

**Reinicio de la API.** Con `systemctl restart servicedesk-api`, el servicio vuelve a responder a través de Nginx en **1,65 segundos**, medidos desde el inicio del reinicio hasta la primera respuesta HTTP 200.

**Reinicio de la VM.** Medimos el reinicio desde el equipo local mediante un sondeo cada 5 segundos:

- La última respuesta 200 antes del reinicio fue a las 11:40:27.
- El journal registra la parada del sistema a las 11:40:33.
- La primera respuesta 200 tras el reinicio fue a las 11:41:51.

El tiempo de recuperación de la VM es de **78 segundos**, con un margen de ±5 segundos por el intervalo de muestreo. Tras el arranque, `servicedesk-api`, `nginx` y `mariadb` están activos y habilitados, por lo que arrancan sin intervención manual.

Durante el reinicio, Nginx respondió con 502 en el primer sondeo posterior al arranque (11:41:46). El proxy estaba activo, pero Gunicorn aún no escuchaba en el puerto 5000. Esto indica un problema de orden de arranque que se documenta como incidencia en la sección de problemas.

## Pruebas de seguridad

Comprobamos desde un equipo externo que los servicios internos no son accesibles:

| Puerto | Servicio | Resultado desde el exterior |
|---|---|---|
| 3306 | MariaDB | Conexión TCP rechazada. |
| 5000 | Gunicorn (API) | Conexión TCP rechazada. |

Ambos puertos responden al ping, pero no aceptan conexiones TCP. En la VM, MariaDB y Gunicorn escuchan solo en `127.0.0.1`, y el firewall (ufw) solo permite los puertos 22, 80 y 443.

## Resumen de resultados

| Bloque | Resultado |
|---|---|
| Funcionales | 5/5 superadas. |
| Integración | 4/4 superadas. |
| Borrado | 3/3 superadas. |
| Recuperación de la API | Superada, 1,65 s. |
| Recuperación de la VM | Superada, 78 s. Incidencia abierta por el 502 transitorio. |
| Seguridad | Superada. |

## Incidencia: 502 durante el reinicio de la VM

Causa: Nginx arranca antes que Gunicorn, de modo que durante unos segundos recibe peticiones y no tiene un backend al que reenviarlas.

Solución prevista: indicar en la unidad de Nginx que debe arrancar después de `servicedesk-api.service` (`After=` y `Wants=`), o reiniciar la API automáticamente si falla al arrancar (`Restart=on-failure`). Tras aplicar la corrección, se repetirá la prueba de reinicio para comprobar que no aparece el 502.
