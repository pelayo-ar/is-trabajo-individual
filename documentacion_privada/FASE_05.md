# USO_FASE_05: Interfaz web

> **Documento privado.** No forma parte de los entregables académicos.
> El fragmento de memoria está en `memoria/fase05/fase05_interfaz_web.md`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 5, Interfaz web.
- **Numeración global del proyecto:** 05.
- **Requisitos del enunciado que cubre:**
  - Consultar incidencias.
  - Crear incidencias.
  - Consultar una incidencia.
  - Modificar su estado.
  - Añadir comentarios.
  - La interfaz usa la API REST y no accede a la base de datos.

## 2. Objetivo y resultado esperado

Disponer de una interfaz web sencilla, servida por la propia API en `127.0.0.1:5000`, que permita realizar las operaciones de la fase sin usar `curl`.

**Resultado obtenido:** la interfaz funciona en la VM. Las pruebas de la sección 14 deben anotarse en la tabla de la sección 12.

## 3. Dependencias y estado previo

- **Fase 3 completada.** La API responde en `127.0.0.1:5000` y las rutas de incidencias, comentarios y usuarios funcionan.
- **Fase 2 completada.** MariaDB operativa con el esquema `servicedesk` y los datos de `datos_prueba.sql`.
- **Fase 4 completada.** Las rutas de `/api/openapi.yaml` y `/api/docs` existen, aunque la fase 4 no es necesaria para la interfaz.

## 4. Requisitos de software, permisos y recursos

- **Python:** 3.14, entorno virtual `~/is-trabajo-individual/venv`.
- **Dependencias nuevas:** ninguna. La interfaz usa HTML, CSS y JavaScript sin frameworks.
- **Navegador:** cualquiera moderno, con soporte de `fetch`, `async/await` y `hashchange`.
- **Permisos:** el usuario `uo300233`. No requiere `sudo` salvo para parar o arrancar MariaDB.
- **Recursos:** despreciables.

## 5. Archivos implicados

| Ruta (desde `~/is-trabajo-individual/servicedesk/api/servicedesk_api`) | Función | Modificado en esta fase |
|---|---|---|
| `__init__.py` | Factoría. Registra el blueprint `interfaz`. | Sí. |
| `interfaz/__init__.py` | Blueprint que sirve `/` y los recursos en `/recursos`. | Sí, creado. |
| `interfaz/static/index.html` | Esqueleto de la página. | Sí, creado. |
| `interfaz/static/app.js` | Vistas (listado, alta, detalle) y llamadas a `/api`. | Sí, creado. |
| `interfaz/static/estilo.css` | Estilos. | Sí, creado. |

## 6. Variables de entorno y configuración

| Variable | Uso |
|---|---|
| `SERVICEDESK_DB_URI` | Conexión de la API a MariaDB. La interfaz no la usa. Ver `USO_FASE_03.md`. |

No se introducen variables nuevas. La interfaz no tiene configuración propia.

## 7. Preparación del entorno

```bash
# Directorio: ~/is-trabajo-individual
source venv/bin/activate
```

Para la puesta en marcha completa, usar el script `servicedesk.sh` (ver `LANZAMIENTO.md`).

## 8. Instalación de dependencias

No aplica. No se añaden paquetes.

## 9. Comandos de puesta en marcha

Desde la raíz del repositorio:

```bash
# Directorio: ~/is-trabajo-individual
./servicedesk.sh arrancar
./servicedesk.sh estado
```

Si la API ya estaba en marcha con código anterior, reiniciarla:

```bash
./servicedesk.sh parar
./servicedesk.sh arrancar
```

Acceso desde el equipo local mediante túnel SSH (sin abrir puertos):

```bash
# Directorio: equipo local
ssh -L 5000:127.0.0.1:5000 uo300233@156.35.165.4
```

Después, `http://localhost:5000` en el navegador.

## 10. Procedimiento de puesta en marcha

1. Arrancar MariaDB y la API con `servicedesk.sh arrancar`.
2. Comprobar `./servicedesk.sh estado`: MariaDB activo, API en marcha y HTTP 200 en `/api/users`.
3. Comprobar los recursos de la interfaz (sección 14, primera tabla).
4. Abrir el túnel SSH y revisar la interfaz en el navegador (sección 14, segunda tabla).

## 11. Parada, reinicio y comprobación

- **Parar la API:** `./servicedesk.sh parar`. MariaDB sigue activo.
- **Parar MariaDB:** `sudo systemctl stop mariadb`. La interfaz mostrará avisos de error 503.
- **Comprobación rápida:**

```bash
# Directorio: cualquiera
curl -i http://127.0.0.1:5000/                  # 200, text/html
curl -i http://127.0.0.1:5000/recursos/app.js   # 200, JavaScript
curl -i http://127.0.0.1:5000/recursos/estilo.css # 200, text/css
```

## 12. Pruebas funcionales

Resultados de la verificación en el navegador. Completar la columna de resultado con lo observado:

| # | Acción | Resultado esperado | Resultado obtenido |
|---|---|---|---|
| 1 | Abrir `/` | Tabla con 5 incidencias de `datos_prueba.sql` | <anotar> |
| 2 | Filtrar por estado `abierta` | Solo abiertas; URL `#/?status=abierta` | <anotar> |
| 3 | Pulsar un título | Detalle con descripción, prioridad, estado y comentarios | <anotar> |
| 4 | Cambiar estado a `resuelta` y guardar | Aviso verde y estado actualizado | <anotar> |
| 5 | Añadir comentario con un autor | Aparece con el nombre del usuario | <anotar> |
| 6 | Crear incidencia con título vacío | Aviso rojo con el error de validación | <anotar> |
| 7 | Crear incidencia válida | Pasa a su detalle con aviso de creada | <anotar> |
| 8 | Botón atrás del navegador | Vuelve a la vista anterior | <anotar> |
| 9 | Parar MariaDB y recargar `/` | Aviso de base de datos no disponible (503), sin trazas | <anotar> |
| 10 | Arrancar MariaDB y recargar | Interfaz operativa sin reiniciar la API | <anotar> |

Pruebas de regresión de la API, que la interfaz utiliza:

```bash
# Directorio: ~/is-trabajo-individual/servicedesk/api
./pruebas_api.sh
grep -H "^HTTP" ../../evidencias/api_*/*.txt | tail -n 16
```

Los códigos deben coincidir con los de la Fase 4.

## 13. Logs y diagnóstico

- **Gunicorn:** registros de acceso y error en `~/is-trabajo-individual/logs/`.
- **Consola del navegador (F12, pestaña Red):** muestra la URL, el código HTTP y la respuesta de cada petición a `/api`. Es el primer punto de diagnóstico de la interfaz.
- **MariaDB:** `journalctl -u mariadb --no-pager | tail -n 30`.

## 14. Resultados esperados y criterios

**Recursos (curl):**

| Petición | Código esperado |
|---|---|
| `GET /` | 200, `text/html` |
| `GET /recursos/app.js` | 200, JavaScript |
| `GET /recursos/estilo.css` | 200, `text/css` |
| `GET /static/app.js` | 404 (la ruta válida es `/recursos`) |

**Navegador:** las 10 pruebas de la sección 12 deben cumplirse.

La fase se considera correcta cuando se cumplen todas las condiciones anteriores y las evidencias de la sección 19 están guardadas.

## 15. Errores habituales

| Síntoma | Causa | Solución |
|---|---|---|
| `/static/app.js` devuelve 404 | Flask reserva `/static` para la aplicación. | Usar `/recursos/app.js`. |
| `/recursos/app.js` devuelve 404 | Gunicorn no se reinició tras el cambio. | `./servicedesk.sh parar` y `arrancar`. |
| `/` devuelve 404 | El blueprint no está registrado en `servicedesk_api/__init__.py`. | Revisar la factoría. |
| La página carga sin datos y aparece un aviso de error | La API no responde o MariaDB está parada. | `./servicedesk.sh estado`; `sudo systemctl start mariadb`. |
| El navegador no conecta a `localhost:5000` | El túnel SSH no está abierto o el puerto local está ocupado. | Abrir el túnel de nuevo o usar otro puerto local, por ejemplo `-L 5050:127.0.0.1:5000`. |
| Gunicorn no arranca, puerto ocupado | Quedó una instancia anterior. | Ver `LANZAMIENTO.md`, sección "Puerto ocupado". |

## 16. Limpieza o reversión

- **Quitar la interfaz** (la API sigue funcionando): eliminar la línea `app.register_blueprint(interfaz_blueprint)` de `servicedesk_api/__init__.py` y reiniciar la API.
- **Restaurar datos de prueba** tras las pruebas de escritura: `sudo mariadb < ~/is-trabajo-individual/servicedesk/bd/datos_prueba.sql`. Vacía las tablas.

## 17. Riesgos y advertencias

- **Sin autenticación.** Cualquiera con acceso a la API puede modificar incidencias. Riesgo asumido hasta la Fase 10. Mientras la API escuche solo en `127.0.0.1`, el acceso requiere túnel SSH.
- **Datos de prueba.** Las pruebas de creación y cambio de estado modifican la base. Ejecutarlas sobre datos de prueba.
- **Dependencia de la API.** Si la API cae, la interfaz no muestra datos. No hay caché en el navegador.
- **Lista de autores completa.** La interfaz descarga todos los usuarios en cada detalle. Válido para la práctica, no para un sistema grande.

## 18. Limitaciones conocidas y tareas pendientes

- Solo accesible por túnel SSH hasta la Fase 6 (Nginx).
- Sin HTTPS hasta la Fase 7 y sin autenticación hasta la Fase 10.
- La interfaz no permite borrar incidencias. El enunciado no lo exige en esta fase.
- Las evidencias de la sección 18 están pendientes de archivar.