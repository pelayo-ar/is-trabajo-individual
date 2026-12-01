# Parte 2, fase 10: Análisis de rendimiento

## 1. Punto de saturación

A partir de la rampa de la fase 9 (1, 5, 10, 20 y 40 conexiones sobre `GET /api/incidents`, con un único worker de Gunicorn):

- **Rodilla:** en torno a 10 conexiones, con unas 314 peticiones por segundo y un p95 de 44 ms en el cliente. Es el último escalón en el que el caudal casi se duplica sin que la latencia suba de forma apreciable.
- **Saturación:** en torno a 20 conexiones, con unas 370 peticiones por segundo. Con 40 conexiones el caudal no sube (370,7 peticiones por segundo) y la latencia se duplica.

El punto de saturación aproximado de esta configuración es de unas **370 peticiones por segundo**, alcanzado con unas **20 conexiones concurrentes**.

## 2. Evolución de la latencia

Se distinguen dos medidas, que no son comparables entre sí:

| Conexiones | Caudal (req/s) | Media cliente | p95 cliente | p95 servidor (Grafana, aprox.) |
|---|---|---|---|---|
| 1 | 29,1 | 34,4 ms | 37,8 ms | ~9-10 ms (inicio de la prueba) |
| 5 | 161,9 | 30,9 ms | 38,1 ms | |
| 10 | 313,9 | 31,8 ms | 44,3 ms | |
| 20 | 373,6 | 53,5 ms | 76,2 ms | |
| 40 | 370,7 | 107,8 ms | 140,9 ms | ~4,7 ms (final de la prueba) |

- **En el cliente**, la latencia se mantiene casi constante hasta 10 conexiones y crece a partir de 20. Ese crecimiento es tiempo de espera en cola.
- **En el servidor**, el p95 medido por la aplicación baja de unos 9-10 ms a unos 4,7 ms durante la prueba. No sube con la carga, porque la medición empieza cuando el worker acepta la petición y no incluye la espera previa.
- La diferencia entre ambas medidas (unos 35 ms en reposo y más de 100 ms con 40 conexiones) corresponde a la red, al cifrado TLS, a Nginx y a la cola previa al worker.

**Lectura.** La cola se forma antes de que la petición llegue a la aplicación, en el tramo entre Nginx y Gunicorn. El tiempo de atención dentro de la aplicación se mantiene bajo durante toda la prueba.

## 3. Recursos que limitan el rendimiento

**Worker único de Gunicorn (recurso limitante).** Durante el escalón de 20 conexiones, una medición puntual con `pidstat` mostró que el proceso Gunicorn consumía unos 80 % de un núcleo. Como la VM tiene 2 núcleos, eso equivale al 40 % de la CPU total.

Con un caudal de unas 370 peticiones por segundo y un 80 % de un núcleo, el coste de CPU por petición es de unos 2,2 ms. El tiempo total por petición en el punto de saturación, calculado como 1 / 370, es de unos 2,7 ms. La diferencia corresponde al tiempo en que el worker espera a MariaDB, que no consume CPU. Un worker síncrono que espera la base de datos no puede atender otra petición mientras tanto, de modo que su capacidad efectiva queda agotada antes de que la CPU llegue al 100 %.

**CPU total de la VM.** El panel de CPU de Grafana, con `rate(...[5m])`, muestra un pico de unos 39 % hacia las 11:12, frente a un reposo de unos 10 %. La cifra del panel coincide con la medición de `pidstat` (40 % de la CPU total), lo que da consistencia a ambas medidas. La CPU total de la máquina no está saturada: más de la mitad de su capacidad queda libre durante la saturación.

**Memoria.** El panel de memoria oscila entre 74 % y 79 % durante la rampa, sin crecer con la carga, y baja en la parte final. No limita el rendimiento.

**Conclusión.** El límite está en el worker único de Gunicorn, que se queda sin capacidad mientras la CPU total de la VM sigue libre. No es una limitación de la máquina ni de la memoria.

## 4. Relación entre carga y consumo de recursos

- Con 1 a 10 conexiones, el consumo de CPU sube a la par que el caudal, y la latencia del cliente se mantiene estable.
- Entre 20 y 40 conexiones, el caudal se estabiliza en unas 370 peticiones por segundo y el consumo de CPU deja de crecer. Lo único que sigue creciendo es la latencia.
- La memoria no varía de forma relevante con la carga.

**Limitación.** El panel de CPU tiene una ventana de 5 minutos y no separa los escalones con precisión. La medición de `pidstat` se hizo en un único escalón, no en toda la rampa.

## 5. Consideraciones sobre la medición

- El generador de carga está en un PC doméstico. La red entre el PC y la VM forma parte de todas las latencias del cliente y no es un dato de la aplicación.
- La prueba solo usa lectura (`GET`). No se ha evaluado la escritura.
- Con un único worker, los resultados describen esa configuración. No se pueden extrapolar a varios workers sin medir de nuevo.
- El panel de peticiones por segundo de Grafana muestra un máximo de unas 200 peticiones por segundo, frente a las 370 de `hey`. Es probable que use una ventana de 5 minutos, pero no está verificado.

## 6. Conclusiones

- **Punto de saturación:** unas 370 peticiones por segundo, con unas 20 conexiones concurrentes. La rodilla está en torno a 10 conexiones.
- **Recurso limitante:** el worker único de Gunicorn, que se queda sin capacidad mientras la CPU total de la VM tiene más de la mitad libre.
- **Memoria:** no limita el rendimiento.
- **Latencia:** el cliente percibe el aumento a partir de 20 conexiones por la cola previa a la aplicación. El servidor no muestra degradación.

**Posibles mejoras**, a valorar como trabajo futuro:

- Aumentar el número de workers y repetir la rampa para medir la mejora. Hay que tener en cuenta que las métricas de `prometheus_client` en memoria no se comparten entre procesos, y que una configuración multiproceso requeriría ajustes adicionales. Esa decisión se documentaría aparte.
- Reducir el coste por petición o el tiempo de espera a MariaDB, solo si el análisis lo justifica.

## 7. Limitaciones

- Los resultados describen una única configuración (un worker), una única red de cliente y una única operación de lectura.
- La rampa duró unos 9 minutos. La medición de CPU del proceso se hizo en un solo escalón.
- La explicación de la diferencia entre 2,2 y 2,7 ms por petición atribuye la espera a MariaDB. Esa atribución es una interpretación y no se ha medido directamente.