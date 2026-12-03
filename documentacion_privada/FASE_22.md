# FASE 22 — Copias de seguridad y recuperación

> Documento privado. No forma parte de los entregables.
>
> Correspondencia: Parte 2, Fase 11 (Copias de seguridad) y Fase 12 (Continuidad y recuperación) del enunciado, y Fase 13 (RPO y RTO) como referencia para el objetivo de RTO. Numeración global: 22.

## 1. Objetivo

Automatizar una copia diaria de `servicedesk`, verificarla y demostrar una restauración medida.

## 2. Dependencias

- MariaDB 11.8.6 operativo.
- Servicio `servicedesk-api` operativo (se detiene durante la restauración).
- Repositorio clonado en `~/is-trabajo-individual`.

## 3. Archivos implicados

| Fichero del repositorio | Instalado en | Función |
|---|---|---|
| `servicedesk/backup/backup_bd.sh` | `/usr/local/lib/servicedesk/backup/` | Genera la copia, calcula SHA-256 y aplica retención. |
| `servicedesk/backup/verificar_copia.sh` | idem | Verifica integridad, huella, marca de fin y restaura en `servicedesk_verificacion`. |
| `servicedesk/backup/restaurar_bd.sh` | idem | Restaura con confirmación `SI` y copia previa. |
| `servicedesk/systemd/servicedesk-backup.service` | `/etc/systemd/system/` | Unidad oneshot que lanza el backup como root. |
| `servicedesk/systemd/servicedesk-backup.timer` | `/etc/systemd/system/` | Programa la copia diaria a las 03:00. |
| `servicedesk/systemd/instalar_backup.sh` | No se instala | Instalador: copia scripts y unidades, activa el timer. |

Directorio de copias: `/var/backups/servicedesk/` (root, 700).

## 4. Instalación

Desde la raíz del repositorio en la VM:

```bash
cd ~/is-trabajo-individual
git pull
chmod +x servicedesk/backup/*.sh servicedesk/systemd/instalar_backup.sh
sudo ./servicedesk/systemd/instalar_backup.sh
```

Salida esperada: el timer aparece con su próxima ejecución a las 03:00.

## 5. Comprobaciones realizadas (salidas reales)

### 5.1 Ejecución del servicio

```bash
sudo systemctl start servicedesk-backup.service
sudo systemctl status servicedesk-backup.service --no-pager
sudo journalctl -u servicedesk-backup.service --no-pager -o cat | tail -n 15
```

Resultado: `Active: inactive (dead)`, `status=0/SUCCESS`. El journal muestra `Copia generada` y `Copias conservadas`.

Nota: `Loaded: ... static` es normal en una unidad oneshot sin `[Install]`. La activa el timer (`TriggeredBy: servicedesk-backup.timer`).

### 5.2 Directorio de copias

```bash
sudo ls -la /var/backups/servicedesk/
```

Durante las pruebas se generaron copias `servicedesk_20261203_*.sql.gz` con su `.sha256`, además de `previa_restauracion_20261203_100850` y `previa_restauracion_20261203_101027`.

### 5.3 Timer

```bash
systemctl is-enabled servicedesk-backup.timer      # enabled
systemctl list-timers servicedesk-backup.timer --no-pager
```

Próxima ejecución: 04/12/2026 a las 03:00.

### 5.4 Verificación

```bash
sudo /usr/local/lib/servicedesk/backup/verificar_copia.sh
```

Sobre `servicedesk_20261203_101026.sql.gz`: todos los pasos `OK` (integridad, SHA-256, volcado completo, restauración, 3 usuarios, 7 incidencias, 7 comentarios).

### 5.5 Prueba de recuperación (repetición limpia)

Recuentos: 0 → 1 → 0 → 1. Copia usada: `servicedesk_20261203_101026.sql.gz`. RTO conseguido: 1,876 s.

Secuencia completa en la sección 7.

## 6. Incidencias de la sesión de pruebas

| Hecho | Causa | Tratamiento |
|---|---|---|
| `ls` con patrón devolvió "Permiso denegado" y luego "No existe". | El patrón `servicedesk_*.sql.gz` se expandía en el shell del usuario, que no puede leer `/var/backups/servicedesk/`. | Expandir dentro de `sudo bash -c '...'`. |
| Dos marcadores tras la primera prueba. | Un bloque con error de asignación se repitió tras insertar el marcador. | Limpieza de marcadores y repetición completa. Solo la repetición se usa como medición. |
| Recuento de incidencias 6 en la línea base y 7 en la verificación. | El cambio ocurrió antes de la copia. | Anotado como estado real del momento de la verificación. |

## 7. Procedimiento de la prueba de recuperación

```bash
# 0. Limpiamos marcadores previos
sudo mariadb -e "DELETE FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"
sudo mariadb -e "SELECT COUNT(*) AS marcadores FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"   # 0

# 1. Creamos el marcador y hacemos la copia
sudo mariadb -e "INSERT INTO servicedesk.incidencias (title, description) VALUES ('MARCADOR_FASE22', 'Registro de prueba de recuperación');"
sudo mariadb -e "SELECT COUNT(*) AS marcadores FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"   # 1
sudo systemctl start servicedesk-backup.service
COPIA=$(sudo bash -c 'ls -1 /var/backups/servicedesk/servicedesk_*.sql.gz | sort -r | head -n 1')
echo "Copia usada: $COPIA"

# 2. Simulamos la pérdida
sudo mariadb -e "DELETE FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"
sudo mariadb -e "SELECT COUNT(*) AS marcadores FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"   # 0

# 3. Restauramos y medimos
INICIO=$(date +%s.%N)
sudo systemctl stop servicedesk-api
printf 'SI\n' | sudo /usr/local/lib/servicedesk/backup/restaurar_bd.sh "$COPIA"
sudo systemctl start servicedesk-api
until [ "$(curl -sk -o /dev/null -w '%{http_code}' https://127.0.0.1/api/incidents)" = "200" ]; do sleep 0.2; done
FIN=$(date +%s.%N)
echo "RTO conseguido: $(echo "$FIN - $INICIO" | bc) s"

# 4. Comprobamos
sudo mariadb -e "SELECT COUNT(*) AS marcadores FROM servicedesk.incidencias WHERE title='MARCADOR_FASE22';"   # 1
```

Nota: `printf 'SI\n' |` evita contar el tiempo de escritura. No usar en producción sin revisar antes qué restaura el script.

## 8. Operación y comandos esenciales

```bash
# Lanzar una copia manual
sudo systemctl start servicedesk-backup.service

# Ver la última ejecución
sudo journalctl -u servicedesk-backup.service --no-pager -o cat | tail -n 20

# Verificar la copia más reciente
sudo /usr/local/lib/servicedesk/backup/verificar_copia.sh

# Restaurar una copia concreta (pide confirmación)
sudo /usr/local/lib/servicedesk/backup/restaurar_bd.sh /var/backups/servicedesk/<fichero>.sql.gz

# Próxima ejecución del timer
systemctl list-timers servicedesk-backup.timer --no-pager
```

## 9. Limpieza de las copias de prueba

Las `previa_restauracion_*` no tienen retención automática. Tras confirmar que no se necesitan:

```bash
sudo ls -la /var/backups/servicedesk/
sudo rm -v /var/backups/servicedesk/previa_restauracion_20261203_100850.sql.gz \
            /var/backups/servicedesk/previa_restauracion_20261203_101027.sql.gz
```

Las copias `servicedesk_20261203_*` se gestionan con la retención de 7 copias. Conviene conservar `servicedesk_20261203_101026.sql.gz` hasta cerrar la memoria.

## 10. Errores habituales

| Síntoma | Causa probable | Solución |
|---|---|---|
| `Permiso denegado` al listar `/var/backups/servicedesk/`. | Directorio de root con modo 700. | Usar `sudo`. |
| `No existe el archivo` con un patrón `*`. | Expansión en el shell del usuario. | `sudo bash -c 'ls ...'`. |
| El servicio falla sin `Dump completed`. | Volcado incompleto. | Revisar `journalctl`; el temporal se elimina solo. |
| `restaurar_bd.sh` aborta en la huella. | Fichero corrupto o `.sha256` ausente. | No restaurar; elegir otra copia. |

## 11. Pendientes y limitaciones

- Definir el RTO objetivo en la Fase 13 y completar la memoria.
- La medición de RTO corresponde a una base de 0,09 MB.