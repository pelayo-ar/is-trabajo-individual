# ServiceDesk – Trabajo individual de Infraestructuras y Sistemas

Implementación de **ServiceDesk**, una aplicación web para la gestión de incidencias, desplegada sobre una máquina virtual Ubuntu 26.04 LTS.

## Contenido del repositorio

- **`servicedesk/api/`**: API REST, interfaz web y documentación OpenAPI.
- **`servicedesk/bd/`**: esquema de la base de datos MariaDB y datos de prueba.
- **`servicedesk/nginx/`**: configuración del servidor web y HTTPS.
- **`servicedesk/systemd/`**: servicios, sincronización y automatización del arranque.
- **`servicedesk/monitorizacion/`**: Prometheus, Node Exporter, Alertmanager y Grafana.
- **`servicedesk/backup/`**: scripts de copia de seguridad, verificación y restauración.
- **`servicedesk/carga/`**: herramientas y scripts para pruebas de carga.
- **`evidencias/`**: resultados y registros de las pruebas realizadas.
- **`LANZAMIENTO.md`**: instrucciones para instalar, configurar, desplegar y administrar el sistema.
- **`servicedesk.sh`**: utilidad para controlar el servicio.

## Puesta en marcha

Consultar [`LANZAMIENTO.md`](LANZAMIENTO.md) para seguir el procedimiento completo de instalación y despliegue.

## Documentación

La descripción detallada de la arquitectura, las decisiones de diseño, la implementación, las configuraciones y las pruebas realizadas se encuentra en la **memoria de prácticas entregada**.
