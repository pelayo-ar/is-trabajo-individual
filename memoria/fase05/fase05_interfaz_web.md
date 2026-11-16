# Fase 5: Interfaz web

## Descripción

La interfaz web de ServiceDesk permite consultar, crear y modificar incidencias y añadir comentarios sin utilizar directamente la API. Se trata de una página sencilla en HTML, CSS y JavaScript sin frameworks. Consume la API REST mediante `fetch` y nunca accede a MariaDB, como exige el enunciado.

## Arquitectura

```text
Navegador
   |
   | HTTP (mismo origen: 127.0.0.1:5000)
   v
Flask + Gunicorn
   |-- /              -> index.html
   |-- /recursos/...  -> app.js, estilo.css
   |-- /api/...       -> API REST
   |
   v
MariaDB (127.0.0.1:3306)
```

La interfaz y la API comparten origen, por lo que el navegador no necesita CORS. Esta decisión simplifica la fase y se mantiene al añadir Nginx en la Fase 6, que servirá ambas cosas desde el mismo punto de entrada.

## Tecnologías

| Componente | Función |
|---|---|
| HTML5 | Estructura de la página. |
| CSS | Presentación sencilla. |
| JavaScript (ES2017+) | Vistas, validación de la respuesta y llamadas a la API con `fetch`. |
| Blueprint de Flask | Sirve la página y los recursos estáticos. |

## Decisiones de diseño

| Decisión | Motivo |
|---|---|
| Interfaz servida desde un blueprint de la API | Mismo origen, sin CORS y sin un segundo proceso. |
| Recursos en `/recursos` y no en `/static` | Flask reserva `/static` para la aplicación. Ver "Problemas encontrados". |
| JavaScript sin frameworks | Práctica didáctica; no se añaden dependencias ni paso de compilación. |
| Vistas seleccionadas por el hash de la URL | Permite el botón atrás y recargar sin servidor de rutas. |
| Texto escapado antes de insertarlo en el DOM | Evita inyecciones HTML a partir de los datos de la base. |
| Errores de la API mostrados tal cual | El usuario ve el motivo real, incluidos los campos no válidos. |

## Funcionalidades

| Funcionalidad | Ruta de la API utilizada |
|---|---|
| Listado con filtros por estado y prioridad | `GET /api/incidents?status=&priority=` |
| Alta de incidencia | `POST /api/incidents` |
| Detalle de incidencia | `GET /api/incidents/{id}` |
| Cambio de estado | `PUT /api/incidents/{id}` (envío parcial) |
| Lista de comentarios | `GET /api/incidents/{id}/comments` |
| Alta de comentario | `POST /api/incidents/{id}/comments` |
| Lista de autores | `GET /api/users` |

## Puesta en marcha

Descrita en `LANZAMIENTO.md`. Resumen:

```bash
./servicedesk.sh arrancar
```

Acceso desde el equipo del administrador mediante túnel SSH:

```bash
ssh -L 5000:127.0.0.1:5000 uo300233@156.35.165.4
```

## Pruebas realizadas

Se ha verificado el funcionamiento de la interfaz en la máquina virtual. Las pruebas funcionales (listado, filtros, detalle, cambio de estado, comentarios, validación, alta y comportamiento con la base de datos parada) y los recursos estáticos se detallan en las evidencias de la fase.

<ANOTAR: resultados de las pruebas con el resumen de cada una>

## Problemas encontrados y solución adoptada

**Recursos estáticos devolvían 404.** La ruta `/static/app.js` no respondía aunque el fichero existía. Flask registra por defecto una ruta `/static/<fichero>` para la aplicación, y esa ruta tiene prioridad sobre el blueprint. Se ha cambiado el prefijo de los recursos del blueprint a `/recursos`, sin modificar la ubicación de los ficheros.

## Limitaciones

- Acceso solo local mediante túnel SSH hasta la Fase 6 (Nginx).
- Sin HTTPS hasta la Fase 7.
- Sin autenticación hasta la Fase 10. Cualquiera con acceso a la API puede modificar datos.
- La interfaz no permite eliminar incidencias. No lo exige el enunciado en esta fase.
- Cada detalle descarga la lista completa de usuarios. Es suficiente para la práctica.

## Evidencias

<INSERTAR: capturas del listado, detalle, aviso de validación y aviso con la base de datos parada>

<INSERTAR: salida de `curl -i` de `/`, `/recursos/app.js` y `/recursos/estilo.css`>