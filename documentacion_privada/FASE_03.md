# USO_FASE_03: API REST

> **Documento privado.** No forma parte de los entregables académicos.
> Los fragmentos de memoria están en `memoria/fase03/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 3, API REST.
- **Numeración global del proyecto:** 03.
- **Requisitos del enunciado que cubre:**
  - API REST con `GET/POST /api/incidents`, `GET/PUT/DELETE /api/incidents/{id}`.
  - Mecanismo para consultar y añadir comentarios asociados a una incidencia.
  - La API se ejecuta sin acceso directo desde Internet (se completa en la Fase 6).

## 2. Objetivo y resultado esperado

Exponer la base de datos `servicedesk` mediante una API Flask servida por Gunicorn en `127.0.0.1:5000`, con validación de datos, errores en JSON y códigos HTTP coherentes.

**Resultado obtenido:** cumplido. Gunicorn arranca con dos workers, `/api/users` responde `200` y el resto de pruebas de las secciones 11 y 12 ha sido verificado por el administrador. Las salidas no se han archivado en el repositorio.

## 3. Dependencias y estado previo

- **Fase 1 completada.** Usuario de sistema `servicedesk`, firewall activo con solo 22/tcp.
- **Fase 2 completada.** MariaDB con el esquema `servicedesk`, usuario `servicedesk_app` con DML y datos de prueba cargados.
- **Decisiones confirmadas:** los valores de `priority` (`baja`, `media`, `alta`, `critica`) y `status` (`abierta`, `en_curso`, `resuelta`, `cerrada`) coinciden entre `models.py` y `schema.sql`.

## 4. Requisitos de software, permisos y recursos

- **Python:** 3.14 (intérprete del sistema, Ubuntu 26.04).
- **Entorno virtual:** `~/is-trabajo-individual/venv`, activado con `source venv/bin/activate`.
- **Dependencias** (`servicedesk/api/requirements.txt`): Flask 3.1.2, Flask-SQLAlchemy 3.1.1, SQLAlchemy 2.0.36, PyMySQL 1.1.1, gunicorn 23.0.0.
- **Permisos:** la API se ejecuta con el usuario `uo300233` en esta fase. El usuario `servicedesk` del sistema se empleará en la Fase 8 (systemd).
- **Base de datos:** usuario `servicedesk_app` con `SELECT, INSERT, UPDATE, DELETE` sobre `servicedesk.*`. No tiene permisos DDL.

## 5. Archivos implicados

| Ruta (desde `~/is-trabajo-individual`) | Función |
|---|---|
| `servicedesk/api/lanzar.py` | Punto de entrada. Crea la aplicación para `lanzar:app`. |
| `servicedesk/api/config.py` | Lee `SERVICEDESK_DB_URI` del entorno y configura el pool de conexiones. |
| `servicedesk/api/requirements.txt` | Dependencias fijadas. |
| `servicedesk/api/openapi.yaml` | Contrato OpenAPI 3.0.3 de la API. Lo sirve `/api/openapi.yaml`. |
| `servicedesk/api/servicedesk_api/__init__.py` | Factoría `create_app()`. Registra errores y el blueprint `/api`. |
| `servicedesk/api/servicedesk_api/models.py` | Modelos `Usuario`, `Incidencia` y `Comentario`, y listas de valores válidos. |
| `servicedesk/api/servicedesk_api/api/__init__.py` | Blueprint `api` e importación de los módulos de rutas. |
| `servicedesk/api/servicedesk_api/api/errores.py` | Manejadores de error que devuelven siempre JSON. |
| `servicedesk/api/servicedesk_api/api/incidencias.py` | Rutas de incidencias y validación de campos. |
| `servicedesk/api/servicedesk_api/api/comentarios.py` | Rutas de comentarios. |
| `servicedesk/api/servicedesk_api/api/usuarios.py` | Ruta de consulta de usuarios. |
| `servicedesk/api/servicedesk_api/api/documentacion.py` | Sirve `/api/docs` (Swagger UI) y `/api/openapi.yaml`. |

## 6. Variables de entorno y configuración

| Variable | Valor | Uso |
|---|---|---|
| `SERVICEDESK_DB_URI` | `mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk` | Conexión a MariaDB. **Obligatoria.** Sin ella, la aplicación no arranca. |

La contraseña no se guarda en ningún fichero. Se introduce en cada sesión:

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
read -rsp "Contraseña de servicedesk_app: " PASS_APP; echo
export SERVICEDESK_DB_URI="mysql+pymysql://servicedesk_app:${PASS_APP}@127.0.0.1:3306/servicedesk"
unset PASS_APP
```

Si la contraseña contiene `@`, `:`, `/`, `#` o `%`, debe codificarse en la URL (`@` → `%40`, `#` → `%23`, `%` → `%25`).

## 7. Preparación del entorno

```bash
# Directorio: ~/is-trabajo-individual
source venv/bin/activate
cd servicedesk/api
python -c "import flask, flask_sqlalchemy, pymysql; print('OK')"
```

## 8. Instalación de dependencias

```bash
# Directorio: ~/is-trabajo-individual
source venv/bin/activate
pip install -r servicedesk/api/requirements.txt
```

## 9. Comandos de puesta en marcha

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
source ../../venv/bin/activate
# (definir SERVICEDESK_DB_URI según la sección 6)
gunicorn -b 127.0.0.1:5000 -w 2 lanzar:app
```

Gunicorn debe mostrar `Listening at: http://127.0.0.1:5000` y dos workers arrancados sin traceback.

**Notas:**
- Gunicorn busca `lanzar.py` en el directorio de trabajo, por lo que el comando debe ejecutarse desde `servicedesk/api`.
- Esta ejecución en primer plano es provisional. En la Fase 8 se gestionará con systemd.

## 10. Parada, reinicio y comprobación

- **Parada:** `Ctrl+C` en la terminal de Gunicorn.
- **Comprobación rápida:** `curl -i http://127.0.0.1:5000/api/users` (debe devolver `200`).
- **Comprobación de la escucha:** `sudo ss -tlnp | grep 5000` (debe mostrar `127.0.0.1:5000`, nunca `0.0.0.0`).

## 11. Pruebas funcionales y de integración

Ejecutar desde una segunda sesión SSH con el entorno activado. Todos los comandos usan `http://127.0.0.1:5000`.

| # | Prueba | Comando | Esperado | Obtenido |
|---|---|---|---|---|
| 1 | Arranque de Gunicorn | `gunicorn -b 127.0.0.1:5000 -w 2 lanzar:app` | Escucha sin errores | ✔ |
| 2 | Usuarios | `curl -i .../api/users` | 200 y 3 usuarios | ✔ |
| 3 | Crear incidencia | `curl -i -X POST .../api/incidents ...` | 201 con cabecera `Location` | ✔ |
| 4 | Consultar incidencia | `curl -s .../api/incidents/<ID>` | 200 | ✔ |
| 5 | Modificar estado | `curl -s -X PUT .../api/incidents/<ID> ...` | 200 con el nuevo estado | ✔ |
| 6 | Listar con filtro | `curl -s ".../api/incidents?status=en_curso"` | 200 con la incidencia | ✔ |
| 7 | Añadir comentario | `curl -i -X POST .../api/incidents/<ID>/comments ...` | 201 | ✔ |
| 8 | Listar comentarios | `curl -s .../api/incidents/<ID>/comments` | 200 con el comentario | ✔ |
| 9 | Eliminar incidencia | `curl -i -X DELETE .../api/incidents/<ID>` | 204 | ✔ |
| 10 | Cascada de comentarios | `curl -i .../api/incidents/<ID>/comments` tras borrar | 404 | ✔ |

## 12. Pruebas de error y validación

| Prueba | Comando | Esperado | Obtenido |
|---|---|---|---|
| Incidencia inexistente | `curl -i .../api/incidents/9999` | 404 JSON | ✔ |
| Datos no válidos | `curl -i -X POST .../api/incidents ...` (título vacío, prioridad `urgente`) | 422 con `detalles` por campo | ✔ |
| JSON mal formado | `curl -i -X POST .../api/incidents ... -d 'no-es-json'` | 400 JSON | ✔ |
| Método no permitido | `curl -i -X PATCH .../api/incidents/1` | 405 JSON | ✔ |
| Usuario inexistente en comentario | `curl -i -X POST .../api/incidents/1/comments ... user_id 999` | 422 en `user_id` | ✔ |
| Documentación OpenAPI | `curl -i .../api/openapi.yaml` | 200 | ✔ |

## 13. Prueba de error de base de datos (se completa en la Fase 14)

```bash
# Directorio: cualquiera
sudo systemctl stop mariadb
curl -i http://127.0.0.1:5000/api/incidents
sudo systemctl start mariadb
```

Esperado: `503` con `"error": "base_datos_no_disponible"`. Pendiente de ejecutar.

## 14. Resultados esperados y criterios

La fase se considera correcta cuando se cumplen todas estas condiciones:
- Gunicorn arranca con dos workers y escucha solo en `127.0.0.1:5000`.
- Las pruebas de las secciones 11 y 12 devuelven los códigos esperados.
- Ningún error devuelve HTML ni trazas Python al cliente.
- La API no puede modificar el esquema con el usuario `servicedesk_app`.

## 15. Logs y diagnóstico

- La salida de Gunicorn muestra cada arranque y los errores de los workers.
- Los errores inesperados quedan registrados con `app.logger.exception` y aparecen en la misma terminal.
- Para comprobar que la API no está expuesta: `sudo ss -tlnp | grep 5000`.

## 16. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| `ModuleNotFoundError: No module named 'lanzar'` | Gunicorn ejecutado fuera de `servicedesk/api`. | `cd ~/is-trabajo-individual/servicedesk/api`. |
| `Falta la variable de entorno SERVICEDESK_DB_URI` | Variable no exportada en esta sesión. | Repetir la sección 6. |
| `Access denied for user 'servicedesk_app'` | Contraseña incorrecta o sin codificar. | Revisar la contraseña y la codificación de caracteres especiales. |
| `Can't connect to MySQL server` / 503 | MariaDB parada. | `sudo systemctl start mariadb`. |
| 404 en `/api/openapi.yaml` | `openapi.yaml` estaba en `servicedesk_api/` en lugar de `servicedesk/api/`. | Resuelto: fichero movido a `servicedesk/api/openapi.yaml`. |

## 17. Limpieza o reversión

- Parar la API: `Ctrl+C`.
- Borrar cachés: `find ~/is-trabajo-individual/servicedesk -name __pycache__ -exec rm -r {} +`.
- No hay datos que revertir: las pruebas de escritura crean y borran incidencias de prueba. Si se quiere restaurar los datos de referencia, ejecutar `sudo mariadb < ~/is-trabajo-individual/servicedesk/bd/datos_prueba.sql` (esto vacía las tablas).

## 18. Riesgos y advertencias

- **Sin autenticación.** Cualquiera que llegue a la API puede modificar incidencias. Riesgo asumido hasta la Fase 10. Actualmente la API escucha solo en local.
- **PUT con envío parcial.** Se aparta del uso estricto de REST. Documentado en `openapi.yaml`.
- **`datos_prueba.sql` vacía las tablas.** No ejecutarlo sobre datos que deban conservarse.
- **`SERVICEDESK_DB_URI` contiene la contraseña.** No copiar el comando `export` en ficheros del repositorio ni en el historial compartido.
- **`.gitignore`:** la raíz del repositorio excluye `venv/`, `__pycache__/` y `*.pyc`.

## 19. Evidencias para la memoria técnica

- Salida de `gunicorn` con los dos workers arrancados.
- Salidas de `curl` de las secciones 11 y 12, con cabeceras (`-i`).
- Salida de `sudo ss -tlnp | grep 5000`.
- Captura de `http://156.35.165.4/api/docs` cuando Nginx esté configurado (Fase 6).

## 20. Limitaciones conocidas y pendientes

- Gunicorn se ejecuta en primer plano; systemd llega en la Fase 8.
- Sin HTTPS ni proxy inverso hasta las fases 6 y 7.
- Sin autenticación (Fase 10).
- Prueba de error de base de datos (sección 13) pendiente de ejecutar; se completa en la Fase 14.
- Las métricas de Prometheus (Parte 2) no existen todavía.