# Fase 13: Monitorización del sistema

## Estado

Node Exporter operativo y verificado. Prometheus configurado; resultados pendientes de evidencia.

## Qué se monitoriza y por qué

Las métricas del sistema operativo se obtienen con Node Exporter. No sustituyen a las métricas de la aplicación, que llegan en la Fase 14. Prometheus recoge esas métricas periódicamente y las conserva para consultarlas y representarlas.

## Node Exporter

Se ejecuta como servicio systemd con un usuario de sistema sin shell. Escucha solo en `127.0.0.1:9100`. Activa el colector systemd, filtrado a `servicedesk-api`, `mariadb` y `nginx`, para exponer el estado de las unidades del servicio sin publicar las del sistema.

Valores puntuales observados durante la verificación: memoria disponible de 5,44·10⁸ y 5,49·10⁸ bytes; carga media de 1 minuto de 0,5 y 0,38; `mariadb.service` en estado `active` (valor 1).

## Prometheus

Recoge cada 15 s los targets `prometheus` (127.0.0.1:9090) y `node` (127.0.0.1:9100). Guarda los datos en `/var/lib/prometheus` con retención de 15 días. Escucha solo en local; el acceso desde el exterior será por túnel SSH, sin abrir puertos.

Pendiente: resultados de `promtool check config`, estado de los targets y consulta `up`.

## Cómo responde esta fase a las preguntas de la práctica

Pendiente de completar con las evidencias.
