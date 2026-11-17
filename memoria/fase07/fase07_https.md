# Fase 7: HTTPS

## Descripción

ServiceDesk se sirve únicamente por HTTPS. Nginx termina la conexión TLS en el puerto 443 y reenvía las peticiones a la API en `127.0.0.1:5000`. El puerto 80 no sirve contenido: responde con una redirección a HTTPS.

## Papel del certificado y del cifrado TLS

HTTP envía los datos en claro. Cualquier equipo en la ruta de la comunicación podría leer o modificar contraseñas, comentarios e incidencias. TLS (*Transport Layer Security*) resuelve esto con dos mecanismos:

1. **Cifrado del canal.** Cliente y servidor negocian una clave de sesión durante el *handshake* y cifran todo el tráfico con ella. Un observador intermedio ve datos cifrados, pero no su contenido.
2. **Autenticación del servidor.** El certificado asocia una clave pública a un nombre o IP. Durante el *handshake*, el servidor demuestra que posee la clave privada correspondiente, de modo que el cliente puede comprobar la identidad del servidor.

El certificado aporta el segundo mecanismo. Para que el cliente lo acepte sin avisos, debe estar firmado por una autoridad en la que confíe. Un certificado autofirmado cifra el canal igual que uno emitido por una autoridad, pero no permite verificar la identidad del servidor: el cliente debe confiar en él manualmente.

## Obtención del certificado autofirmado

El certificado se ha generado con OpenSSL directamente en la máquina virtual, con un único comando:

```bash
sudo openssl req -x509 -nodes -newkey rsa:2048 -sha256 -days 365 \
  -keyout /etc/ssl/private/servicedesk.key \
  -out /etc/nginx/ssl/servicedesk.crt \
  -subj "/C=ES/O=ServiceDesk/CN=servicedesk" \
  -addext "subjectAltName=DNS:servicedesk,DNS:localhost,IP:156.35.165.4,IP:127.0.0.1" \
  -addext "basicConstraints=critical,CA:FALSE" \
  -addext "keyUsage=critical,digitalSignature,keyEncipherment" \
  -addext "extendedKeyUsage=serverAuth"
```

Explicación de los parámetros:

- `-x509` firma el certificado con su propia clave, de ahí que sea autofirmado.
- `-newkey rsa:2048` genera la clave RSA de 2048 bits y el certificado en el mismo paso.
- `-sha256` es el algoritmo de firma.
- `-days 365` fija la validez del certificado.
- `-nodes` deja la clave sin contraseña, para que Nginx pueda arrancar sin intervención en la Fase 8.
- `subjectAltName` incluye `DNS:servicedesk`, `DNS:localhost`, `IP:156.35.165.4` e `IP:127.0.0.1`. Los clientes validan el nombre o la IP del SAN, no el CN, así que la IP del servidor debe estar ahí.
- `basicConstraints=critical,CA:FALSE` indica que es un certificado de servidor y que no puede firmar otros certificados.
- `keyUsage` limita la clave a firma digital y cifrado de clave.
- `extendedKeyUsage=serverAuth` limita el uso a la autenticación de servidores TLS.

La clave privada se guarda en `/etc/ssl/private/servicedesk.key` con propiedad `root` y permisos `600`. El certificado público está en `/etc/nginx/ssl/servicedesk.crt`.

Comprobación del resultado: `subject` e `issuer` son idénticos, la validez es de 365 días (17/11/2026 a 17/11/2027) y el SAN contiene la IP `156.35.165.4`.