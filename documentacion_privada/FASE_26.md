# USO_FASE_26: Reinicio de la infraestructura
 
> **Documento privado.** No forma parte de los entregables.
 
## 1. Identificación
 
- **Numeración global:** 26.
- **Parte 2, fase 15 del enunciado:** «Reinicio de la infraestructura».
- **Requisito:** tras reiniciar la VM, todos los servicios necesarios arrancan sin intervención manual, y el servicio vuelve a estar disponible.
 
## 2. Objetivo y resultado esperado
 
Demostrar el arranque automático de la infraestructura y medir el tiempo hasta la primera respuesta correcta de la API.
 
Resultado esperado:
 
- Las 11 unidades de la tabla de la sección 5 están `enabled` y `active`.
- `systemctl --failed` no muestra unidades fallidas.
- `https://156.35.165.4/health` responde `200`.
- Los targets de Prometheus (`node`, `prometheus`, `servicedesk`) están en `up`.
 
## 3. Dependencias
 
Deben estar operativas las fases anteriores (12 a 25): Prometheus, Node Exporter, Alertmanager, receptor de alertas, Grafana, copias de seguridad y la API con su health check.
 
## 4. Requisitos
 
- Acceso SSH a la VM con el usuario `uo300233`.
- Permiso `sudo` para `reboot` y `systemctl`.
- PowerShell de Windows con `curl.exe` para la medición externa.
- La contraseña de SSH y la de `servicedesk_app` se introducen en cada sesión; no se guardan en ficheros.
 
## 5. Archivos y componentes implicados
 
| Componente | Unidad | Configuración |
|---|---|---|
| Cortafuegos | `ufw` | Reglas gestionadas con `ufw` |
| Protección SSH | `fail2ban` | Jail `sshd` |
| Base de datos | `mariadb` | `/etc/mysql/mariadb.conf.d/50-server.cnf` |
| API | `servicedesk-api` | `/etc/systemd/system/servicedesk-api.service`; variables en `/etc/servicedesk/servicedesk.env` (permisos 600) |
| Proxy | `nginx` | `/etc/nginx/sites-enabled/servicedesk` |
| Copias de seguridad | `servicedesk-backup.timer` | Timer de systemd |
| Node Exporter | `node_exporter` | Unidad propia |
| Prometheus | `prometheus` | `/etc/prometheus/prometheus.yml` |
| Alertmanager | `alertmanager` | Unidad propia |
| Receptor de alertas | `alert-receiver` | Escribe en `/var/lib/servicedesk-alertas/alertas.jsonl` |
| Grafana | `grafana-server` | Unidad propia |
 
## 6. Variables de entorno y configuración
 
- `SERVICEDESK_DB_URI` se define en `/etc/servicedesk/servicedesk.env`. Su formato es `mysql+pymysql://servicedesk_app:<CONTRASEÑA>@127.0.0.1:3306/servicedesk`. No se documenta la contraseña real.
- El fichero debe tener permisos 600 y propietario `root`.
 
## 7. Preparación
 
Desde la raíz del repositorio en la VM:
 
```bash
cd ~/is-trabajo-individual
mkdir -p evidencias/fase26
```
 
## 8. Habilitación de las unidades
 
Antes del reinicio, comprobamos que todas las unidades están habilitadas. Si alguna aparece como `disabled`, la habilitamos:
 
```bash
sudo systemctl enable nginx mariadb servicedesk-api prometheus alertmanager node_exporter grafana-server alert-receiver servicedesk-backup.timer ufw fail2ban
```
 
Directorio de ejecución: cualquiera. Comando en la VM.
 
## 9. Comprobación previa al reinicio
 
Ejecutar en la VM desde `~/is-trabajo-individual`:
 
```bash
{
  echo "== Unidades habilitadas =="
  for u in nginx mariadb servicedesk-api prometheus alertmanager node_exporter grafana-server alert-receiver servicedesk-backup.timer ufw fail2ban; do
    echo "$u: enabled=$(systemctl is-enabled $u 2>/dev/null) active=$(systemctl is-active $u)"
  done
  echo "== Puertos en escucha =="
  sudo ss -tlnp
  echo "== Comprobaciones HTTP =="
  curl -sk -o /dev/null -w "health HTTPS: %{http_code}\n" https://127.0.0.1/health
  curl -sk -o /dev/null -w "api via nginx: %{http_code}\n" https://127.0.0.1/api/incidents
  curl -s -o /dev/null -w "gunicorn directo: %{http_code}\n" http://127.0.0.1:5000/health
  curl -s -o /dev/null -w "prometheus: %{http_code}\n" http://127.0.0.1:9090/-/ready
  curl -s -o /dev/null -w "alertmanager: %{http_code}\n" http://127.0.0.1:9093/-/ready
  curl -s -o /dev/null -w "node_exporter: %{http_code}\n" http://127.0.0.1:9100/metrics
  curl -s -o /dev/null -w "grafana: %{http_code}\n" http://127.0.0.1:3000/api/health
  echo "== Alertas activas en Prometheus =="
  curl -s http://127.0.0.1:9090/api/v1/alerts
} | tee evidencias/fase26/antes_reinicio.txt
```
 
Resultado esperado: todas las unidades `enabled` y `active`, todos los códigos `200` y ninguna alerta activa.
 
## 10. Reinicio
 
En la VM:
 
```bash
date '+%Y-%m-%d %H:%M:%S' | tee evidencias/fase26/inicio_reinicio.txt
sudo reboot
```
 
La sesión SSH se cerrará. Esperar al menos 1 o 2 minutos antes de reconectar.
 
## 11. Medición desde el equipo local
 
En PowerShell de Windows:
 
```powershell
$inicio = Get-Date
$limite = $inicio.AddMinutes(5)
do {
  $codigo = curl.exe -sk -o NUL -w "%{http_code}" https://156.35.165.4/health
  if ($codigo -eq "200") { break }
  if ((Get-Date) -ge $limite) { Write-Host "ERROR: sin respuesta 200 tras 300 s"; break }
  Start-Sleep -Seconds 1
} while ($true)
"Primera respuesta 200: " + (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
```
 
Anotar la hora de la primera respuesta `200`. Resultado esperado: una respuesta `200` antes de cinco minutos.
 
## 12. Comprobación posterior
 
Reconectar por SSH y ejecutar en la VM:
 
```bash
cd ~/is-trabajo-individual
{
  echo "== Arranque de esta sesión de boot =="
  uptime -s
  echo "== Unidades habilitadas y activas =="
  for u in nginx mariadb servicedesk-api prometheus alertmanager node_exporter grafana-server alert-receiver servicedesk-backup.timer ufw fail2ban; do
    echo "$u: enabled=$(systemctl is-enabled $u 2>/dev/null) active=$(systemctl is-active $u) desde=$(systemctl show -p ActiveEnterTimestamp --value $u)"
  done
  echo "== Unidades fallidas =="
  systemctl --failed --no-pager
  echo "== Comprobaciones HTTP =="
  curl -sk -o /dev/null -w "health HTTPS: %{http_code}\n" https://127.0.0.1/health
  curl -sk -o /dev/null -w "api via nginx: %{http_code}\n" https://127.0.0.1/api/incidents
  curl -s -o /dev/null -w "prometheus: %{http_code}\n" http://127.0.0.1:9090/-/ready
  curl -s -o /dev/null -w "alertmanager: %{http_code}\n" http://127.0.0.1:9093/-/ready
  curl -s -o /dev/null -w "node_exporter: %{http_code}\n" http://127.0.0.1:9100/metrics
  curl -s -o /dev/null -w "grafana: %{http_code}\n" http://127.0.0.1:3000/api/health
  echo "== Escucha de puertos =="
  sudo ss -tlnp
  echo "== Errores del arranque =="
  sudo journalctl -b -p warning --no-pager
} | tee evidencias/fase26/despues_reinicio.txt
```
 
Resultado esperado: las mismas unidades `enabled` y `active`, ninguna unidad fallida y los mismos códigos `200` que antes del reinicio.
 
## 13. Verificación de la monitorización
 
Targets de Prometheus:
 
```bash
curl -s http://127.0.0.1:9090/api/v1/targets | python3 -c "import sys,json; [print(t['labels'].get('job'), t['health']) for t in json.load(sys.stdin)['data']['activeTargets']]"
```
 
Resultado esperado: `node`, `prometheus` y `servicedesk` con estado `up`.
 
Alertas en Alertmanager y en Prometheus:
 
```bash
curl -s http://127.0.0.1:9093/api/v2/alerts
curl -s http://127.0.0.1:9090/api/v1/alerts
```
 
Registro del receptor de alertas:
 
```bash
sudo tail -n 10 /var/lib/servicedesk-alertas/alertas.jsonl
```
 
Journal de la API y acceso directo a Gunicorn:
 
```bash
sudo journalctl -b -u servicedesk-api --no-pager | head -n 20
curl -s -o /dev/null -w "gunicorn directo: %{http_code}\n" http://127.0.0.1:5000/health
```
 
Análisis del arranque:
 
```bash
systemd-analyze critical-chain servicedesk-api.service
systemd-analyze blame | head -n 20
```
 
## 14. Acceso a Grafana
 
Desde PowerShell, abrir el túnel:
 
```powershell
ssh -L 3000:127.0.0.1:3000 uo300233@156.35.165.4
```
 
Después abrir `http://127.0.0.1:3000` en el navegador. Grafana no muestra la caída: Prometheus no registró muestras durante el reinicio y Grafana representa esos datos como ausentes, no como valor de error.
 
## 15. Errores habituales
 
| Síntoma | Causa probable | Qué hacer |
|---|---|---|
| Una unidad aparece como `disabled` tras el reinicio | No se habilitó antes | `sudo systemctl enable <unidad>` y repetir el reinicio |
| `/health` responde `503` durante unos segundos | MariaDB aún no ha arrancado | Esperar; si persiste, `sudo systemctl status mariadb` |
| `/health` no responde tras cinco minutos | Revisar la API | `sudo systemctl status servicedesk-api` y `sudo journalctl -u servicedesk-api -n 50` |
| Gunicorn no arranca y el journal muestra `RuntimeError: Falta la variable de entorno SERVICEDESK_DB_URI` | `servicedesk.env` no se carga o está mal escrito | Comprobar `EnvironmentFile` en la unidad y los permisos del fichero |
| El túnel de Grafana no conecta | El túnel SSH se cerró con el reinicio | Volver a ejecutar el comando `ssh -L` |
| `ServiceDeskAPIDown` no aparece en el registro | Monitorización apagada durante el reinicio | Comportamiento esperado; ver la sección 17 |
 
## 16. Evidencias para la memoria
 
Guardar en `evidencias/fase26/`:
 
- `antes_reinicio.txt`
- `inicio_reinicio.txt`
- `despues_reinicio.txt`
- Salida de `systemd-analyze critical-chain` y `systemd-analyze blame`
 
Anotar también la hora de la primera respuesta `200` del paso 11.
 
## 17. Limitaciones conocidas
 
- **Punto ciego.** La alerta `ServiceDeskAPIDown` no detecta una caída completa de la VM, porque Prometheus también se apaga. Mejora propuesta: comprobación externa a la VM.
- **Dashboard.** Grafana no muestra la caída, solo un hueco de datos.
- **Avisos del journal.** Los avisos de `mariadb`, `cron`, Xen y SMBus son propios del entorno y no afectan al servicio. Las entradas `[UFW BLOCK]` son tráfico externo rechazado, no un fallo.
