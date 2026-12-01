# Parte 2, fase 9: Generación de carga

## Objetivo

Comprobar cómo responde ServiceDesk al aumentar la concurrencia sobre `GET /api/incidents`, localizar la rodilla de la curva y el punto de saturación, y relacionar los resultados con las métricas de Prometheus y Grafana.

## Metodología

La carga se generó con `hey` desde un PC con Windows, a través de HTTPS (Nginx, puerto 443) contra la VM. Se realizó una rampa de cinco escalones de concurrencia (1, 5, 10, 20 y 40 conexiones), de 60 segundos cada uno, con una pausa de 60 segundos entre escalones. La rampa se ejecutó entre las 11:03:03 y las 11:12:04 del 1 de diciembre de 2026.

Durante la prueba, la aplicación ejecutaba Gunicorn con un único worker (`-w 1`), decisión tomada en la fase 3 para simplificar la instrumentación de métricas en memoria. El script de la rampa, `prueba_carga.ps1`, se versiona en `servicedesk/monitorizacion/carga/`.

## Resultados

| Conexiones | Peticiones/s | Media | p50 | p95 | p99 | Respuestas no 200 |
|---|---|---|---|---|---|---|
| 1 | 29,1 | 34,4 ms | 33,2 ms | 37,8 ms | 68,8 ms | 0 |
| 5 | 161,9 | 30,9 ms | 29,6 ms | 38,1 ms | 44,3 ms | 0 |
| 10 | 313,9 | 31,8 ms | 29,4 ms | 44,3 ms | 53,7 ms | 0 |
| 20 | 373,6 | 53,5 ms | 51,0 ms | 76,2 ms | 87,9 ms | 0 |
| 40 | 370,7 | 107,8 ms | 105,6 ms | 140,9 ms | 152,1 ms | 0 |

Las 75 028 peticiones de la prueba devolvieron HTTP 200. No se registró ningún error.

## Análisis

**Escalado lineal hasta 10 conexiones.** Al pasar de 1 a 5 conexiones, el caudal crece casi cinco veces y la latencia media se mantiene en torno a 31 ms. De 5 a 10 conexiones, el caudal se duplica (161,9 a 313,9 peticiones por segundo) sin que la latencia suba de forma apreciable. En este tramo, el servicio atiende la concurrencia sin formar cola.

**Rodilla en 10 conexiones.** Es el último escalón con caudal casi máximo y latencia contenida (p95 de 44 ms). A partir de aquí, cada conexión adicional aporta poco caudal y aumenta la espera.

**Saturación en 20 conexiones.** El caudal sube solo un 19 % (de 313,9 a 373,6 peticiones por segundo), mientras la latencia media casi se duplica (de 31,8 a 53,5 ms).

**Meseta con 40 conexiones.** El caudal se mantiene en 370 peticiones por segundo y la latencia se duplica de nuevo. Es el comportamiento típico de un cuello de botella fijo: añadir clientes solo aumenta el tiempo de espera.

**Comprobación de coherencia.** Según la ley de Little, la concurrencia dividida entre el caudal da el tiempo medio por petición. Para 20 conexiones: 20 / 373,6 = 53,5 ms, y para 40: 40 / 370,7 = 107,9 ms. Ambos valores coinciden con las medias medidas, lo que indica que los datos de `hey` son internamente consistentes.

**Latencia de base.** Con una sola conexión, la latencia media es de 34 ms. Este valor incluye la red entre el PC y la VM, el cifrado TLS, Nginx, Gunicorn y la consulta a MariaDB. Una parte importante corresponde a la red y no a la aplicación.

## Relación con Prometheus y Grafana

El panel de latencia de la API muestra un p95 del servidor de unos 9 a 10 ms al inicio de la prueba, que desciende hasta unos 4,7 ms al final. La media pasa de unos 5 ms a unos 1,7 ms. Este dato es clave: la latencia que mide la aplicación es muy inferior a la que mide `hey`, porque la medición del servidor empieza cuando el worker acepta la petición. El tiempo de espera antes de esa aceptación, la red y el cifrado TLS quedan fuera de esa medición.

De ahí se deduce que el aumento de latencia observado con 20 y 40 conexiones se produce antes de que la petición llegue al worker, es decir, en la cola de conexiones entre Nginx y Gunicorn. Si la aplicación tardara más en atender cada petición, el p95 del servidor subiría al aumentar la carga, y no es lo que se observa.

El tiempo medio de servicio que se deduce de la saturación es de unos 2,7 ms por petición (1 / 370 peticiones por segundo). Es coherente con la latencia media del servidor, de unos 2 a 3 ms al final de la rampa. Con un único worker síncrono, este valor sugiere que el worker está ocupado casi todo el tiempo durante la saturación. Esta hipótesis debe confirmarse con el uso de CPU del proceso Gunicorn, que todavía no se ha analizado.

El panel de peticiones por segundo muestra un máximo de unos 200 peticiones por segundo, inferior a los 370 de `hey`, y la curva sube de forma gradual. El panel de CPU de la misma prueba usa `rate(...[5m])`, y el panel de peticiones tiene el mismo patrón de subida suave, por lo que es probable que también use una ventana de 5 minutos. Esta suposición no está verificada: hay que comprobar la consulta del panel y, si procede, repetir la figura con `rate(...[1m])`.

**Consumo de CPU y memoria.** El panel de CPU total alcanza un máximo de unos 39 % hacia las 11:12, frente a un reposo de unos 10 %. El panel de memoria oscila entre el 74 % y el 79 % de uso durante toda la rampa, sin crecer con la carga. Con una medición puntual de `pidstat` durante el escalón de 20 conexiones, el proceso Gunicorn consumió unos 80 % de un núcleo, equivalente al 40 % de la CPU total de la VM. Esa cifra coincide con el panel de CPU, pero el dato de `pidstat` procede de una medición aparte y debe citarse como tal.

## Limitaciones

- La medición de `hey` incluye la red doméstica entre el PC y la VM, por lo que las latencias absolutas no son comparables con mediciones internas.
- La prueba se limita a un endpoint de lectura. No se ha medido la carga de escritura.
- El uso de CPU del proceso se ha medido en un único escalón (20 conexiones). No se ha repetido en el resto de escalones.
- Con un único worker, el resultado describe el comportamiento de esa configuración. No describe el de la aplicación con varios workers.

## Figuras propuestas

Se pueden incluir estas figuras en la memoria. Sus datos ya están disponibles, salvo donde se indica.

- **Figura 1. Caudal y latencia p95 frente a concurrencia (`hey`).** Gráfica de líneas con la concurrencia en el eje x, las peticiones por segundo en el eje y izquierdo y el p95 en el eje y derecho. Muestra la rodilla y la meseta de forma directa. Se puede generar con los cinco puntos de la tabla de resultados.
- **Figura 2. Latencia de la API en Grafana durante la rampa.** Captura del panel de latencia, con el rango de la prueba visible. Sirve para comparar la latencia del servidor con la de `hey`.
- **Figura 3. Peticiones por segundo en Grafana durante la rampa.** Captura del panel de peticiones, después de revisar la ventana de `rate`. Pendiente de la verificación anterior.
- **Figura 4. CPU y memoria durante la rampa (Grafana).** Capturas disponibles: panel de CPU total (pico de unos 39 %) y panel de memoria (74 a 79 % de uso). Conviene incluirlas juntas con el rango de la prueba visible.