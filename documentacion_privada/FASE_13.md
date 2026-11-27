# Fase 13: Monitorización del sistema (Prometheus y Node Exporter)

**Parte 2, fase 2 del enunciado.** Numeración global: 13.

**Estado:** Node Exporter instalado y verificado por el usuario. Prometheus configurado, pendiente de evidencias.

## 1. Requisitos del enunciado que cubre

- Desplegar Prometheus y un exportador de métricas del sistema (Node Exporter).
- Node Exporter expone CPU, memoria, filesystems, disco, red y load average.
- Prometheus recoge y almacena las métricas.

## 2. Objetivo y resultado esperado

Métricas del sistema recogidas por Prometheus y consultables con PromQL. Node Exporter escucha en `127.0.0.1:9100`; Prometheus, en `127.0.0.1:9090`. Ninguno de los dos puertos se publica en ufw.

## 3. Dependencias

- Fase 8 (systemd): la unidad `servicedesk-api` debe estar operativa, porque se monitoriza.
- Parte 2, Fase 1 (indicadores): define el colector systemd para `mariadb`, `nginx` y `servicedesk-api`.

## 4. Requisitos

- Ubuntu 26.04.1 LTS con acceso `sudo`.
- Node Exporter 1.12.1 (`linux-amd64`).
- Prometheus 3.15.0 (`linux-amd64`), con `promtool`.

## 5. Archivos implicados

| Ruta en la VM | Origen en el repositorio | Función |
|---|---|---|
| `/usr/local/bin/node_exporter` | Descarga oficial | Binario de Node Exporter. |
| `/usr/local/bin/prometheus` | Descarga oficial | Binario de Prometheus. |
| `/usr/local/bin/promtool` | Descarga oficial | Validación de configuración y reglas. |
| `/etc/systemd/system/node_exporter.service` | `servicedesk/monitorizacion/node_exporter.service` | Unidad de Node Exporter. |
| `/etc/prometheus/prometheus.yml` | `servicedesk/monitorizacion/prometheus.yml` | Configuración de recogida. |
| `/etc/systemd/system/prometheus.service` | `servicedesk/monitorizacion/prometheus.service` | Unidad de Prometheus. |
| `/var/lib/prometheus/` | Creado en la instalación | Datos de la base de series temporales (retención 15 días). |

## 6. Usuarios y directorios

```bash
sudo useradd --system --no-create-home --shell /usr/sbin/nologin node_exporter
sudo useradd --system --no-create-home --shell /usr/sbin/nologin prometheus
sudo mkdir -p /etc/prometheus /var/lib/prometheus
sudo chown prometheus:prometheus /var/lib/prometheus
```

## 7. Instalación de Node Exporter

Descarga y verificación desde `/tmp`:

```bash
cd /tmp
curl -LO https://github.com/prometheus/node_exporter/releases/download/v1.12.1/node_exporter-1.12.1.linux-amd64.tar.gz
curl -LO https://github.com/prometheus/node_exporter/releases/download/v1.12.1/sha256sums.txt
sha256sum -c --ignore-missing sha256sums.txt
tar -xzf node_exporter-1.12.1.linux-amd64.tar.gz
sudo install -m 0755 node_exporter-1.12.1.linux-amd64/node_exporter /usr/local/bin/node_exporter
node_exporter --version
```

Unidad, desde `~/is-trabajo-individual`:

```bash
sudo install -m 0644 servicedesk/monitorizacion/node_exporter.service /etc/systemd/system/node_exporter.service
sudo systemctl daemon-reload
sudo systemctl enable --now node_exporter
systemctl status node_exporter --no-pager
```

## 8. Instalación de Prometheus

Descarga y verificación desde `/tmp`:

```bash
cd /tmp
curl -LO https://github.com/prometheus/prometheus/releases/download/v3.15.0/prometheus-3.15.0.linux-amd64.tar.gz
curl -LO https://github.com/prometheus/prometheus/releases/download/v3.15.0/sha256sums.txt
sha256sum -c --ignore-missing sha256sums.txt
tar -xzf prometheus-3.15.0.linux-amd64.tar.gz
sudo install -m 0755 prometheus-3.15.0.linux-amd64/prometheus /usr/local/bin/prometheus
sudo install -m 0755 prometheus-3.15.0.linux-amd64/promtool /usr/local/bin/promtool
prometheus --version
```

Configuración, desde `~/is-trabajo-individual`:

```bash
sudo install -m 0644 servicedesk/monitorizacion/prometheus.yml /etc/prometheus/prometheus.yml
promtool check config /etc/prometheus/prometheus.yml
```

Unidad:

```bash
sudo install -m 0644 servicedesk/monitorizacion/prometheus.service /etc/systemd/system/prometheus.service
sudo systemctl daemon-reload
sudo systemctl enable --now prometheus
systemctl status prometheus --no-pager
```

## 9. Comprobación

```bash
sudo ss -tlnp | grep -E ':(9090|9100)\s'
curl -s 'http://127.0.0.1:9090/api/v1/query?query=up' | python3 -m json.tool | head -n 40
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -c "import sys,json; [print(t['labels']['job'], t['health']) for t in json.load(sys.stdin)['data']['activeTargets']]"
```

Resultado esperado: puertos solo en `127.0.0.1`; `up` = 1 para `prometheus` y `node`.

**Resultados obtenidos:** pendiente de pegar las salidas.

## 10. Errores habituales

- **`promtool check config` falla**: revisar la sintaxis YAML de `/etc/prometheus/prometheus.yml`.
- **Target `node` en `down`**: comprobar `systemctl status node_exporter` y `curl http://127.0.0.1:9100/metrics`.
- **Prometheus no arranca por permisos**: comprobar que `/var/lib/prometheus` pertenece a `prometheus`.