# USO_FASE_20: Generación de carga y pruebas de rendimiento

> **Documento privado.** No forma parte de los entregables. Se guarda en `documentacion_privada/USO_FASE_20.md`.

## 1. Identificación

- **Numeración global:** 20.
- **Parte y fase oficiales:** Parte 2, fase 9 (generación de carga).
- **Requisitos del enunciado que cubre:** generar carga con `ab`, `wrk`, `hey` o equivalente; estudiar peticiones por segundo, tiempo de respuesta, errores, consumo de CPU y memoria; relacionar los resultados con Prometheus y Grafana.

## 2. Objetivo y resultado esperado

Medir cómo responde ServiceDesk al aumentar la concurrencia sobre `GET /api/incidents` y localizar la rodilla (punto a partir del cual la latencia crece sin ganar caudal) y el punto de saturación.

Resultado esperado: una tabla por escalón con peticiones por segundo, latencias p50, p95 y p99, y ausencia de errores, más la correlación con las métricas de Prometheus y Grafana en los mismos intervalos.

## 3. Dependencias y estado previo

Deben estar operativos en la VM antes de empezar:

- `servicedesk-api`, `nginx`, `mariadb` (Fases 5 a 8).
- `prometheus`, `node_exporter`, `alertmanager`, `grafana-server` y `alert-receiver` (Fases 13 a 19).
- Métricas `servicedesk_http_*` visibles en `http://127.0.0.1:5000/metrics` (Fase 14).
- Gunicorn con `-w 1`, como se dejó en la Fase 14.

Comprobación previa en la VM:

```bash
cd ~/is-trabajo-individual
curl -s http://127.0.0.1:5000/metrics | grep -E '^servicedesk_' | cut -d'{' -f1 | sort -u
systemctl is-active servicedesk-api nginx mariadb prometheus alertmanager node_exporter alert-receiver grafana-server
systemctl show servicedesk-api -p ExecStart --no-pager
free -m
```

## 4. Requisitos de software

**En el PC con Windows (generador):**

- `hey.exe` para Windows, descargado de las releases oficiales de hey en GitHub. Antes de usarlo, comprobar su sha256.
- PowerShell (incluido en Windows).
- Acceso HTTPS a `156.35.165.4`.

**En la VM:** no se instala nada para la carga. Solo se necesitan las herramientas de observación ya presentes (Grafana, Prometheus).

## 5. Archivos implicados

| Archivo | Función |
|---|---|
| `servicedesk/monitorizacion/carga/prueba_carga.ps1` | Ejecuta la rampa de concurrencias, guarda la salida de `hey` por escalón, registra marcas de tiempo y aplica el criterio de parada por 5xx. Versionado en el repositorio. |
| `evidencias/fase20_AAAAMMDD_HHMMSS/marcas.txt` | Horas de inicio y fin de cada escalón. Se usan para acotar el rango en Grafana. |
| `evidencias/fase20_AAAAMMDD_HHMMSS/hey_cN.txt` | Salida completa de `hey` para cada concurrencia N. |
| `servicedesk/api/servicedesk_api/api/incidencias.py` | Endpoint `GET /api/incidents` sobre el que se carga. |
| `servicedesk/nginx/default_https.conf` | Punto de entrada HTTPS por el que pasa la carga. |

Ejemplo de estructura de evidencias:

```text
evidencias/fase20_20261201_110303/
├── marcas.txt
├── hey_c1.txt
├── hey_c5.txt
├── hey_c10.txt
├── hey_c20.txt
└── hey_c40.txt
```

## 6. Variables y configuración

El script tiene estos parámetros, todos con valor por defecto:

| Parámetro | Valor por defecto | Significado |
|---|---|---|
| `-Url` | `https://156.35.165.4/api/incidents` | Endpoint de prueba. |
| `-Niveles` | `1, 5, 10, 20, 40` | Concurrencias de la rampa. |
| `-Duracion` | `60` | Segundos por escalón. |
| `-Pausa` | `60` | Reposo entre escalones. |

No hay secretos en el procedimiento. La prueba no requiere credenciales.

## 7. Preparación del entorno (PC)

Descargar `hey_windows_amd64.exe`, comprobar su sha256 y renombrarlo a `hey.exe` en una carpeta de trabajo. Copiar también `prueba_carga.ps1` y `servicedesk.crt` a esa carpeta.

Confiar el certificado autofirmado en el almacén del usuario, sin permisos de administrador. Es necesario porque `hey` verifica el certificado TLS:

```powershell
cd <carpeta_de_trabajo>
certutil -addstore -user Root servicedesk.crt
```

Si PowerShell bloquea la ejecución del script, permitirla solo para la sesión actual:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

## 8. Procedimiento de ejecución

1. Hacer la comprobación previa de la sección 3 en la VM. Si la RAM disponible está por debajo de 300 MiB o la swap sigue creciendo, reiniciar primero `servicedesk-api` y esperar a que el sistema se estabilice.
2. Abrir Grafana (túnel SSH, ver `USO_FASE_16.md`) y el dashboard "ServiceDesk - Operación" con un rango de 30 minutos.
3. En el PC, desde la carpeta de trabajo:

   ```powershell
   .\prueba_carga.ps1
   ```

4. Vigilar Grafana durante la prueba. Detener con `Ctrl+C` si se cumple cualquier criterio de parada.
5. Al terminar, copiar la carpeta `evidencias\fase20_*` al repositorio de evidencias, o guardarla junto a las demás de la Fase 9.
6. Guardar capturas de Grafana del intervalo completo y de cada escalón.

## 9. Criterios de parada

- Más del 5 % de respuestas 5xx en un escalón. El script se detiene solo.
- Memoria disponible por debajo de 100 MiB, o swap creciendo sin control. Comprobar en Grafana y detener manualmente.
- Pérdida de la conexión SSH o de la respuesta de la VM. Detener manualmente.

Si se detiene la prueba, comprobar que `servicedesk-api` sigue activo y que `/health` responde 200 antes de cerrar la sesión.

## 10. Comprobación de resultados

Por escalón, `hey` debe mostrar:

- Todas las respuestas con código `[200]`. Cualquier otro código debe anotarse y explicarse.
- Caudal (`Requests/sec`) y latencias p50, p95 y p99.

Coherencia: `concurrencia / caudal` debe aproximarse a la latencia media. Con los datos del 1 de diciembre, por ejemplo, 40 / 370,7 ≈ 108 ms, frente a una media medida de 107,8 ms.

Grafana, en el mismo intervalo de `marcas.txt`:

- `rate(servicedesk_http_requests_total[1m])` debe acercarse al caudal de `hey`. Si el panel muestra valores bastante menores, revisar la ventana de `rate`, porque un `[5m]` suaviza y retrasa la curva.
- `histogram_quantile(0.95, rate(servicedesk_http_request_duration_seconds_bucket[1m]))` da la latencia del servidor.
- `100 * (1 - avg(rate(node_cpu_seconds_total{mode="idle"}[1m])))` da la CPU.
- `node_memory_MemAvailable_bytes` y uso de swap.

## 11. Diagnóstico

**`x509: certificate signed by unknown authority`.** El certificado no está en el almacén de confianza del usuario. Repetir la importación de la sección 7 y comprobar que `servicedesk.crt` es el de la VM.

**`hey` no se reconoce como comando.** El script se ejecuta desde una carpeta distinta de la del ejecutable. Usar `.\hey.exe` desde la carpeta de trabajo, o comprobar la ruta.

**Gráficas de Grafana sin correspondencia con la prueba.** La zona horaria del navegador no coincide con la de la VM (CET). Ajustar la zona horaria del dashboard o convertir las marcas.

**Latencia del servidor muy inferior a la de `hey`.** Es esperable. La latencia que mide la aplicación empieza cuando el worker acepta la petición, así que no incluye la espera en cola ni el tiempo de red y TLS. Ver la memoria de la fase.

**Alertas disparadas durante la prueba.** Es esperado. Anotar la hora y no silenciarlas: forman parte de la evidencia de la Fase 8.

## 12. Limpieza y reversión

Retirar el certificado del almacén del usuario cuando termine la fase:

```powershell
certutil -delstore -user Root "servicedesk"
```

En la VM no hay que revertir nada. La prueba no modifica la base de datos, porque solo hace peticiones `GET`.

## 13. Riesgos y advertencias

- La prueba consume recursos de la VM, que tiene 2 núcleos y 1,6 GiB de RAM con swap ya en uso. No ejecutar la rampa en paralelo con otras pruebas ni con tareas pesadas.
- La prueba se hace sobre la VM propia, con el endpoint autorizado. No ejecutar nunca contra otras direcciones.
- No cambiar el número de workers durante la fase. La comparación con dos workers es una prueba separada y debe documentarse aparte.

## 14. Evidencias para la memoria

- Carpeta `evidencias/fase20_*` completa: `marcas.txt` y los `hey_cN.txt`.
- Capturas de Grafana: latencia de la API, peticiones por segundo, CPU y memoria, con el rango de la prueba visible.
- Extracto de `alertas.jsonl` de la VM si se disparan alertas.
- Comprobación previa de la sección 3 (salida del bloque de comandos).

## 15. Limitaciones conocidas y pendientes

- El generador está en el PC, a través de la red doméstica. La latencia incluye la red, así que no es comparable con una medición interna a la VM.
- La prueba usa un único endpoint de lectura. No se ha medido la carga de escritura (POST).
- Resultados registrados: CPU total de la VM con un máximo de unos 39 % y memoria entre 74 % y 79 % durante la rampa. Con `pidstat`, el proceso Gunicorn consumió unos 80 % de un núcleo con 20 conexiones (medición puntual de un escalón). Este resultado se usa en la Fase 10 (global 21).
- La ventana de `rate` del panel de peticiones por segundo sigue sin verificarse. El panel de CPU usa `[5m]`, lo que hace probable el mismo criterio en el de peticiones. Pendiente: comprobar la consulta del panel y, si procede, repetir la figura con `[1m]`.
- Comparación con dos workers: no realizada. Se propone como trabajo futuro, no como requisito de la fase.