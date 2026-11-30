# Fase 16 (Parte 2, Fase 5): Dashboard con Grafana

## Objetivo

Disponer de un dashboard que permita a un operador comprobar de un vistazo si ServiceDesk funciona, a partir de las métricas que recoge Prometheus.

## Arquitectura de la visualización

Grafana se instala en la misma VM y escucha solo en `127.0.0.1:3000`. Usa Prometheus (`127.0.0.1:9090`) como fuente de datos. No se publica en Internet: el acceso se realiza mediante un túnel SSH, de modo que solo queda expuesto el puerto 22, como en el resto de la práctica.

```text
Operador (navegador)
     |  túnel SSH (puerto 22)
     v
Grafana (127.0.0.1:3000)
     |
     v
Prometheus (127.0.0.1:9090)
     |             |
     v             v
Node Exporter   ServiceDesk /metrics
(127.0.0.1:9100) (127.0.0.1:5000)
```

## Decisiones

| Decisión | Motivo |
|---|---|
| Grafana desde el repositorio apt oficial | Actualizaciones mediante el gestor de paquetes y servicio `grafana-server` gestionado por systemd. |
| Escucha solo en local | Evita exponer un panel de administración en Internet. |
| Acceso por túnel SSH | Mantiene la política de un único puerto expuesto (22), sin reglas nuevas en ufw. |
| Dashboard en un único JSON importable | Facilita reproducir el dashboard en otra instalación. |
| Organización en tres bloques | Estado general arriba, después sistema y aplicación, para leer de arriba abajo. |

## Contenido del dashboard

**Estado general:** API ServiceDesk (`up{job="servicedesk"}`), Node Exporter, MariaDB (colector systemd de Node Exporter), disponibilidad de la API en los últimos cinco minutos y carga del sistema.

**Sistema:** CPU (`100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[5m])))`), RAM usada, uso del disco raíz y tráfico de red.

**Aplicación:** peticiones por segundo, errores HTTP por segundo, latencia media y percentil 95 de la API.

Los umbrales de color se basan en los de la Fase 6 (CPU 90 %, disco 85 %) y en la capacidad real de la VM (2 CPU, 1,6 GiB de RAM).