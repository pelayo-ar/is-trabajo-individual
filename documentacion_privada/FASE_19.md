# USO_FASE_19: Notificación de alertas (Parte 2, Fase 8, numeración global 19)

## 1. Identificación
- Parte 2, Fase 8 del enunciado: "Notificación". Una alerta generada por Prometheus llega a Alertmanager y se entrega al receptor configurado.
- Mecanismo elegido: webhook local en 127.0.0.1:5001. Email queda como mejora opcional.

## 2. Requisitos previos
- Fase 7 (global 18) operativa: Prometheus con el job `servicedesk` en `UP` y `prometheus.yml` cargando `alerts.yml`.
- Alertmanager activo en 127.0.0.1:9093.
- Usuario de sistema `alertas` (sin shell ni home).

## 3. Archivos implicados
| Fichero | Función |
|---|---|
| `servicedesk/monitorizacion/alert_receiver.py` | Receptor webhook. Guarda cada alerta en `/var/lib/servicedesk-alertas/alertas.jsonl`. |
| `servicedesk/monitorizacion/alert-receiver.service` | Unidad systemd del receptor. |
| `servicedesk/monitorizacion/alertmanager.yml` | Ruta y receptor de Alertmanager. |

## 4. Puesta en marcha
Desde `~/is-trabajo-individual`:

```bash
sudo useradd --system --no-create-home --shell /usr/sbin/nologin alertas
sudo mkdir -p /var/lib/servicedesk-alertas
sudo chown alertas:alertas /var/lib/servicedesk-alertas

sudo mkdir -p /opt/servicedesk/monitorizacion
sudo cp servicedesk/monitorizacion/alert_receiver.py /opt/servicedesk/monitorizacion/
sudo cp servicedesk/monitorizacion/alert-receiver.service /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now alert-receiver

amtool check-config servicedesk/monitorizacion/alertmanager.yml
sudo cp servicedesk/monitorizacion/alertmanager.yml /etc/alertmanager/alertmanager.yml
sudo systemctl restart alertmanager
```

## 5. Prueba de extremo a extremo
```bash
date '+%Y-%m-%d %H:%M:%S'                 # anotar la hora de parada
sudo systemctl stop servicedesk-api
# Esperar ~1 min 30 s (for: 1m + scrape + group_wait)
curl -s http://127.0.0.1:9093/api/v2/alerts | python3 -m json.tool | head -n 40   # alerta activa
cat /var/lib/servicedesk-alertas/alertas.jsonl                                   # firing
sudo systemctl start servicedesk-api
# Esperar ~1 min
tail -n 2 /var/lib/servicedesk-alertas/alertas.jsonl                             # resolved
```

Resultado esperado: una línea `firing` y, tras el arranque, una línea `resolved` para `ServiceDeskAPIDown`.

## 6. Diagnóstico
```bash
systemctl status alert-receiver alertmanager
sudo journalctl -u alert-receiver --no-pager | tail -n 20
sudo journalctl -u alertmanager --no-pager | tail -n 20
curl -s http://127.0.0.1:9090/api/v1/alerts | python3 -m json.tool | head -n 40
```

## 7. Errores habituales
- **No llega ninguna notificación:** comprobar que `alertmanager.yml` está en `/etc/alertmanager/` y que el receptor escucha (`ss -tlnp | grep 5001`).
- **`Permission denied` al escribir el JSONL:** el directorio debe pertenecer a `alertas`.
- **Alerta sin pasar a firing:** el job `servicedesk` debe estar `UP` antes de parar la API.

## 8. Limitaciones
- Las marcas de tiempo son de recepción en el receptor, no del momento de evaluación en Prometheus.
- El receptor no autentica las peticiones; por eso solo escucha en 127.0.0.1.

## 9. Evidencias para la memoria
- Salida de `alertas.jsonl` con `firing` y `resolved`.
- Captura de la alerta en Prometheus (`/alerts`) y en Alertmanager mientras está activa.
- Hora de parada (journal de `servicedesk-api`) y tiempo de detección calculado.