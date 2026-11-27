# Parte 2. Estrategia de monitorización: definición de indicadores

## Objetivo

Antes de instalar herramientas de monitorización, definimos qué aspectos del servicio ServiceDesk necesitamos observar. Los indicadores se agrupan en tres ámbitos: infraestructura, servicio y base de datos. Para cada uno justificamos por qué lo consideramos necesario y de dónde obtendremos el dato.

## Punto de partida

Medimos el estado de la máquina virtual antes de elegir los indicadores, porque los recursos disponibles condicionan qué herramientas podemos instalar. Los datos son de la fecha 26/11/2026.

| Recurso | Valor medido |
|---|---|
| Procesador | 2 núcleos |
| Memoria RAM | 1,6 GiB total, 409 MiB usados, 1,2 GiB disponibles |
| Swap | 1,2 GiB total, 172 MiB usados |
| Disco `/` | 18 GB total, 9,2 GB usados (54 %), 7,9 GB libres |
| Servicios activos | MariaDB 11.8.6, Nginx, `servicedesk-api`, fail2ban, SSH |
| Monitorización | Ningún componente instalado (Prometheus, Node Exporter, Grafana y Alertmanager no están en ejecución) |

Dos conclusiones de este punto de partida:

1. La memoria disponible es suficiente para la aplicación actual, pero con poco margen para añadir cuatro servicios de monitorización. Por eso medimos el consumo real tras cada instalación antes de dar por válida la configuración.
2. El disco tiene espacio libre, pero el uso ya supera la mitad de la capacidad. Un indicador de espacio libre es necesario para detectar el crecimiento de logs y copias de seguridad, que la Fase 11 introducirá.

## Indicadores de infraestructura

Obtenemos los indicadores de infraestructura con Node Exporter, que expone las métricas del sistema operativo para que Prometheus las recoja.

| Indicador | Métrica de referencia | Justificación |
|---|---|---|
| Uso de CPU | `node_cpu_seconds_total` (modo `idle`) | Con 2 núcleos, una carga sostenida penaliza directamente la latencia de la API. |
| Memoria disponible | `node_memory_MemAvailable_bytes` | Es el recurso más escaso de la VM. Usamos la memoria disponible, no la libre, porque el kernel usa caché de disco que puede liberarse. |
| Espacio libre en disco | `node_filesystem_avail_bytes` (montaje `/`) | Un disco lleno impide escribir logs, la base de datos y las copias de seguridad. Solo nos interesa el sistema de ficheros raíz; los `tmpfs` y `/boot` no almacenan datos del servicio. |
| Tráfico de red | `node_network_receive_bytes_total` y `node_network_transmit_bytes_total` | Permite relacionar la carga de las pruebas de la Fase 9 con el tráfico real de la máquina. |
| Carga del sistema | `node_load1` | Resume la cola de procesos pendientes. Comparado con el número de núcleos, indica saturación. |

## Indicadores de servicio

Los indicadores de servicio describen lo que percibe el usuario de ServiceDesk. Los obtenemos de dos fuentes, según la fase en la que se implementen.

| Indicador | Fuente | Justificación |
|---|---|---|
| Número de peticiones | Registro de acceso de Nginx (`/var/log/nginx/access.log`) y, en la Fase 3, métrica de la aplicación | Mide el volumen de uso del servicio. |
| Errores HTTP (4xx y 5xx) | Registro de Nginx y, en la Fase 3, métrica de la aplicación | Distinguimos los errores de cliente (4xx) de los errores del servicio (5xx). Los 5xx son los que indican un fallo. |
| Latencia | Histograma de la aplicación (Fase 3) | Tiempo de respuesta que la API tarda en atender cada petición. Es el indicador de experiencia de usuario más directo. |
| Disponibilidad de la API | `up` de Prometheus sobre el endpoint de métricas, y el endpoint `/health` | Indica si el servicio responde. Es el indicador principal para la alerta de API caída. |

El registro de Nginx sirve como fuente provisional para las peticiones y los errores. Su limitación es que no mide la latencia y que solo cuenta lo que llega a través del proxy. Por eso la Fase 3 añadirá métricas propias de la aplicación.

## Indicadores de base de datos

El enunciado exige monitorizar, como mínimo, la disponibilidad de la base de datos.

| Indicador | Fuente | Justificación |
|---|---|---|
| Disponibilidad de MariaDB | Estado de la respuesta de `/health` (consulta `SELECT 1` desde la API) | Comprueba la dependencia real que necesita la aplicación: que la API pueda ejecutar consultas. |
| Estado de la unidad `mariadb` | Colector `systemd` de Node Exporter, pendiente de verificar | Complementa al anterior: `/health` indica que la base de datos no responde, pero no la causa. El estado de la unidad permite distinguir un proceso parado de una base de datos bloqueada. |

Elegimos `/health` y no un exportador específico de MariaDB para no añadir otro proceso a una máquina con memoria limitada. Si el colector `systemd` no permite obtener el estado de la unidad, se evaluará un exportador de MariaDB en la fase correspondiente.

## Decisiones de acceso

Prometheus y Grafana no se publican en Internet. El operador accede a Grafana mediante un túnel SSH, que reenvía los puertos locales de la VM al equipo desde el que trabaja. Con ello no se abren puertos nuevos en el cortafuegos, y se mantiene la política de exposición de la Parte 1: solo quedan accesibles desde Internet los puertos 22, 80 y 443.

## Relación con las fases siguientes

Esta definición se usará en las fases siguientes:

- Fase 2: instalación de Node Exporter y Prometheus para los indicadores de infraestructura.
- Fase 3: métricas propias de la aplicación para peticiones, errores y latencia.
- Fase 4: endpoint `/health` para la disponibilidad de la base de datos.
- Fase 6: umbrales para cada indicador. Los valores se justificarán en esa fase, no aquí.
