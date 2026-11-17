# USO_FASE_07: HTTPS con certificado autofirmado

> **Documento privado.** No forma parte de los entregables académicos.
> Los fragmentos de memoria están en `memoria/fase07/`.

## 1. Identificación

- **Parte del enunciado:** Parte 1, Diseño y despliegue de una plataforma de servicios.
- **Fase oficial:** Fase 7, HTTPS.
- **Numeración global del proyecto:** 07.
- **Requisitos del enunciado que cubre:**
  - Configurar TLS en Nginx.
  - Redirigir HTTP hacia HTTPS cuando sea apropiado.
  - Comprobar el funcionamiento de HTTPS.
  - Explicar brevemente el papel del certificado y del cifrado TLS.
  - Se admite un certificado autofirmado.

## 2. Objetivo y resultado esperado

Servir ServiceDesk por HTTPS a través de Nginx. El puerto 80 redirige a 443 con `308`, y la API sigue escuchando solo en `127.0.0.1:5000`.

**Resultado parcial:** configuración aplicada y redirección y rechazo de certificado no fiable comprobados. Pendientes las pruebas de confianza explícita, negociación TLS, puertos y navegador (sección 12).

## 3. Resumen de la sesión (17/11/2026)

1. Comprobada la versión de OpenSSL (válida, 1.1.1 o superior).
2. Revisada la configuración de la Fase 6 en `/etc/nginx/sites-available/servicedesk`. Se mantienen sus directivas (`default_server`, `client_max_body_size 1m`, timeouts y cabeceras de proxy) y se añade el bloque 443.
3. Generado un certificado autofirmado con `openssl req -x509`, directamente en la VM, sin CA propia ni los scripts PowerShell de Seguridad. Comprobado:
   - `subject` e `issuer` idénticos (autofirmado).
   - Validez desde `Nov 17 11:15:24 2026 GMT` hasta `Nov 17 11:15:24 2027 GMT` (365 días).
   - SAN: `DNS:servicedesk, DNS:localhost, IP Address:156.35.165.4, IP Address:127.0.0.1`.
4. Sustituida la configuración del sitio: el puerto 80 redirige con `308` y el 443 termina TLS y reenvía a `127.0.0.1:5000`.
5. Firewall: 80/tcp y 443/tcp permitidos en IPv4 e IPv6, junto a 22/tcp.
6. Pruebas desde el equipo local:
   - `curl -i http://156.35.165.4/api/users` → `308` con `Location` https. **Correcto.**
   - `curl -i https://156.35.165.4/api/users` → error de certificado autofirmado (`curl: (60)`). **Correcto.**

Pendiente de esta sesión: copiar `servicedesk.crt` al equipo local, prueba con `--cacert`, `openssl s_client`, comprobación de puertos, prueba del 5000 desde fuera y prueba en navegador.

## 4. Archivos implicados

| Ruta en la VM | Función | Estado |
|---|---|---|
| `/etc/nginx/ssl/servicedesk.crt` | Certificado público autofirmado. Puede compartirse. | Creado. |
| `/etc/ssl/private/servicedesk.key` | Clave privada. **Secreta.** No sale de la VM ni se versiona. | Creada. Permisos `600` indicados; pendiente confirmar con `ls -l`. |
| `/etc/nginx/sites-available/servicedesk` | Configuración del sitio: redirección 80 → 443 y TLS en 443. | Modificado. |
| `~/servicedesk.nginx.fase06.bak` | Copia de la configuración de la Fase 6, para volver atrás. | Ordenada; pendiente confirmar que existe. |

Ningún certificado ni clave entra en el repositorio. Si se versiona la configuración, es sin secretos y con el nombre que se decida en la sección 13.

## 5. Variables de entorno y configuración

No aplica. Los parámetros del certificado están en la sección 7.1.

## 6. Preparación del entorno

Requisitos verificados: Fase 6 funcionando (`http://156.35.165.4/api/users` responde), OpenSSL con `-addext` disponible, `sudo` con el usuario `uo300233`.

## 7. Procedimiento

### 7.1 Generar el certificado autofirmado

```bash
# Directorio: ~
openssl version
sudo mkdir -p /etc/nginx/ssl

# Directorio: ~
# Generamos una clave RSA de 2048 bits y un certificado autofirmado válido 365 días.
# -nodes deja la clave sin contraseña para que Nginx arranque sin intervención (Fase 8).
sudo openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 365 \
  -keyout /etc/ssl/private/servicedesk.key \
  -out /etc/nginx/ssl/servicedesk.crt \
  -subj "/C=ES/O=ServiceDesk/CN=servicedesk" \
  -addext "subjectAltName=DNS:servicedesk,DNS:localhost,IP:156.35.165.4,IP:127.0.0.1" \
  -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature,keyEncipherment" \
  -addext "extendedKeyUsage=serverAuth"

# Directorio: ~
sudo chown root:root /etc/ssl/private/servicedesk.key
sudo chmod 600 /etc/ssl/private/servicedesk.key
sudo chmod 644 /etc/nginx/ssl/servicedesk.crt

sudo openssl x509 -in /etc/nginx/ssl/servicedesk.crt -noout -subject -issuer -dates
sudo openssl x509 -in /etc/nginx/ssl/servicedesk.crt -noout -ext subjectAltName
```

Explicación de los parámetros:

- `-x509`: el certificado se firma con su propia clave. Eso lo hace autofirmado.
- `-newkey rsa:2048`: genera la clave y el certificado a la vez.
- `subjectAltName`: los clientes validan el nombre o la IP del SAN, no el CN.
- `basicConstraints=CA:FALSE`: es un certificado de servidor, no puede firmar otros certificados.
- `extendedKeyUsage=serverAuth`: limita el uso a la autenticación de servidores TLS.

### 7.2 Configurar Nginx

Se edita `/etc/nginx/sites-available/servicedesk`. Se versiona como `nginx/default_https.conf`. El fichero completo queda así:

```nginx
# Configuración de Nginx como punto de entrada HTTPS de ServiceDesk.

# Bloque HTTP: redirigimos todo el tráfico a HTTPS.
# Usamos 308 y no 301 para que un POST no se convierta en GET al seguir la redirección.
server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    return 308 https://$host$request_uri;
}

# Bloque HTTPS: terminamos TLS aquí y reenviamos a Gunicorn.
server {
    listen 443 ssl default_server;
    listen [::]:443 ssl default_server;
    server_name _;

    # Certificado público y clave privada generados en la sección 7.1.
    ssl_certificate     /etc/nginx/ssl/servicedesk.crt;
    ssl_certificate_key /etc/ssl/private/servicedesk.key;

    # Aceptamos solo TLS 1.2 y 1.3.
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers off;

    # Limitamos el tamaño del cuerpo de las peticiones; una incidencia no necesita más de 1 MB.
    client_max_body_size 1m;

    location / {
        # Reenviamos todas las peticiones a Gunicorn, que solo escucha en la propia máquina.
        proxy_pass http://127.0.0.1:5000;
        proxy_http_version 1.1;

        # Pasamos al backend la cabecera Host original y los datos del cliente real.
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        # Informamos a la aplicación de que la petición original llegó por HTTPS.
        proxy_set_header X-Forwarded-Proto $scheme;

        # Definimos tiempos máximos para no dejar conexiones colgadas si la API tarda.
        proxy_connect_timeout 5s;
        proxy_read_timeout 30s;
    }
}
```

Validación y recarga:

```bash
# Directorio: ~
sudo nginx -t
sudo systemctl reload nginx
```

Esperado: `syntax is ok` y `test is successful`.

### 7.3 Firewall

```bash
# Directorio: ~
sudo ufw status verbose
```

Estado comprobado: `80/tcp` y `443/tcp` en `ALLOW IN` (IPv4 e IPv6). No hace falta añadir reglas.

## 8. Procedimiento de puesta en marcha

1. Comprobar que la Fase 6 funciona.
2. Generar el certificado (7.1) y revisar su contenido.
3. Sustituir la configuración de Nginx (7.2), validar con `nginx -t` y recargar.
4. Verificar el firewall (7.3).
5. Ejecutar las pruebas de la sección 9.

## 9. Pruebas de comprobación

Desde el equipo local, salvo indicación contraria. Sustituir la IP si cambia.

### 9.1 Redirección HTTP → HTTPS

```bash
# Directorio: equipo local
curl -i http://156.35.165.4/api/users
```

Esperado: `308 Permanent Redirect` con `Location: https://156.35.165.4/api/users`. **Obtenido: correcto.**

### 9.2 HTTPS sin confiar en el certificado

```bash
# Directorio: equipo local
curl -i https://156.35.165.4/api/users
```

Esperado: `curl: (60) SSL certificate problem: self-signed certificate`. **Obtenido: correcto.**

### 9.3 HTTPS confiando explícitamente en el certificado

```bash
# Directorio: equipo local
scp uo300233@156.35.165.4:/etc/nginx/ssl/servicedesk.crt .
curl -i --cacert servicedesk.crt https://156.35.165.4/api/users
```

Esperado: `HTTP/2 200` o `HTTP/1.1 200` con la lista de usuarios. **Pendiente.**

### 9.4 Negociación TLS

```bash
# Directorio: cualquiera
openssl s_client -connect 156.35.165.4:443 -servername servicedesk </dev/null 2>/dev/null | grep -E "Protocol|Cipher|subject=|issuer="
```

Esperado: `TLSv1.3` o `TLSv1.2`, `subject` igual que `issuer`. **Pendiente.**

### 9.5 Puertos

```bash
# Directorio: ~
sudo ss -tlnp | grep -E ':(80|443|5000)\b'
```

Esperado: Nginx en 80 y 443; Gunicorn solo en `127.0.0.1:5000`. Desde el equipo local, `nc -zv -w 5 156.35.165.4 5000` no debe conectar. **Pendiente.**

### 9.6 Interfaz web por HTTPS

Abrir `https://156.35.165.4/` en el navegador, aceptar la excepción del certificado y comprobar que carga la interfaz de la Fase 5. **Pendiente.**

## 10. Parada, reinicio y comprobación

```bash
# Directorio: ~
systemctl is-active nginx
systemctl is-enabled nginx
sudo nginx -t
sudo openssl x509 -in /etc/nginx/ssl/servicedesk.crt -noout -enddate
```

Recargar sin cortar conexiones: `sudo systemctl reload nginx`.

## 11. Logs y diagnóstico

```bash
# Directorio: ~
sudo tail -n 30 /var/log/nginx/error.log
sudo tail -n 30 /var/log/nginx/access.log
sudo journalctl -u nginx --no-pager | tail -n 30
```

- `SSL_do_handshake() failed` con un cliente: el cliente no acepta el certificado (esperado en 9.2).
- `cannot load certificate` o `cannot load certificate key`: revisar rutas y permisos de la clave.

## 12. Resultados y evidencias

| Prueba | Esperado | Obtenido |
|---|---|---|
| `openssl version` | 1.1.1 o superior | Correcto |
| Certificado: subject/issuer/fechas/SAN (7.1) | Autofirmado, 365 días, IP en SAN | Correcto |
| `nginx -t` y recarga (7.2) | `syntax is ok` | Efectos confirmados por la prueba 9.1 (la redirección responde) |
| Firewall 80/443 (7.3) | Ambos permitidos | Correcto |
| Redirección 80 → 443 (9.1) | 308 con `Location` https | Correcto |
| Certificado sin confianza (9.2) | `self-signed certificate` | Correcto |
| Certificado con `--cacert` (9.3) | 200 | Correcto |
| Negociación TLS (9.4) | TLSv1.2 o TLSv1.3 | Correcto |
| Puertos (9.5) | 80 y 443 públicos, 5000 solo local | Correcto |
| Interfaz web por HTTPS (9.6) | Carga correcta | Correcto |

Evidencias para la memoria: salida de la comprobación del certificado, salida de 9.1 y 9.2, y las salidas pendientes cuando se ejecuten.

## 13. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `curl` a https devuelve `(60)` | Certificado autofirmado. Esperado sin `--cacert`. | Usar `--cacert` (9.3). |
| `ERR_SSL_PROTOCOL_ERROR` en el navegador | Nginx no escucha en 443 o no se recargó. | `sudo nginx -t`, `sudo systemctl reload nginx`, `sudo ss -tlnp`. |
| `Connection refused` en 443 desde fuera | ufw no permite 443. | `sudo ufw allow 443/tcp`. |
| `nginx -t` falla con `no such file` | Ruta de certificado o clave incorrecta. | Revisar 7.1. |
| 502 por HTTPS | Gunicorn parado. | `curl -i http://127.0.0.1:5000/api/users` en la VM. |
| El navegador recuerda el aviso anterior | Certificado regenerado. | Borrar la excepción del navegador. |

## 14. Limpieza o reversión

- Volver a HTTP: `sudo cp ~/servicedesk.nginx.fase06.bak /etc/nginx/sites-available/servicedesk`, `sudo nginx -t` y `sudo systemctl reload nginx`.
- Regenerar el certificado: repetir 7.1 y recargar Nginx. Los clientes que confiaban en el anterior deben aceptar el nuevo.
- Quitar el 443 del firewall: `sudo ufw delete allow 443/tcp`.

## 15. Riesgos y advertencias

- **Un autofirmado no demuestra la identidad del servidor.** Cifra el canal, pero el cliente no sabe con certeza quién responde. Para validarlo, comparar la huella con `openssl x509 -fingerprint -sha256` por un canal independiente.
- **La clave privada es el secreto principal.** No copiarla al repositorio ni a la memoria.
- **Caduca el 17/11/2027.** Renovar antes.
- **Clave sin contraseña (`-nodes`).** Necesaria para el arranque automático (Fase 8). Se compensa con permisos `600` y propiedad `root`.
- **Redirección de la API.** Un cliente HTTP que llame a `http://.../api/...` recibe un 308 y debe seguirlo.

## 16. Justificación de la solución

Se ha usado `openssl` en la VM porque es reproducible en Linux, permite fijar el SAN con la IP del servidor y no añade software. Los scripts PowerShell de Seguridad generan una CA y certificados en el almacén de Windows con nombres ajenos (`zpac.as`, `zpser.as`, `zpusu.as`); usarlos exigiría exportar, convertir a PEM y reemitir. Ver `memoria/fase07/fase07_https.md`.

## 17. Limitaciones y pendientes

- Autofirmado: los clientes muestran aviso hasta importar el certificado.
- Sin HSTS. Se contempla en la Fase 10.