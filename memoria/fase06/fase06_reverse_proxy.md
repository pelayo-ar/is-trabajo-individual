# Fase 6: Nginx como reverse proxy

## ¿Qué es un reverse proxy?

Es un servidor que recibe las peticiones de los clientes en nombre de otros servidores y las reenvía a ellos. El cliente solo habla con el proxy y no sabe qué máquina o proceso atiende realmente su petición. La respuesta vuelve por el mismo camino.

## ¿Por qué lo utilizamos?

- Tenemos un único punto de entrada (puerto 80, y después 443), en lugar de exponer Gunicorn en su propio puerto.
- Gunicorn puede seguir escuchando solo en `127.0.0.1`, de modo que nadie llega a él directamente desde Internet.
- Nginx gestiona mejor las conexiones lentas y los errores de red, y en la Fase 7 será el lugar donde se configure TLS.
- Podemos añadir límites de tamaño y tiempos de espera sin tocar la aplicación.

## ¿Qué servicios están expuestos externamente?

- **Nginx (puerto 80/tcp):** recibe las peticiones de la interfaz web y de la API.
- **SSH (puerto 22/tcp):** acceso de administración, según la Fase 1.

## ¿Qué servicios permanecen accesibles solo desde la máquina local?

- **Gunicorn/Flask (127.0.0.1:5000):** solo recibe peticiones que llegan desde Nginx.
- **MariaDB (127.0.0.1:3306):** solo la API accede a la base de datos.

## Configuración aplicada

(Incluir el fichero `default.conf` de la sección 2 de la guía y la salida de `sudo ss -tlnp` y `sudo ufw status verbose`.)

## Pruebas realizadas

(Pegar las salidas de `curl` y `nc` de la sección 4 una vez ejecutadas.)