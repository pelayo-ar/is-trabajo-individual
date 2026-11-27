# USO_FASE_12: Definición de indicadores

> Documento privado. No forma parte de la entrega.
>
> **Correspondencia:** Parte 2 (operación), Fase 1 del enunciado. Numeración global: fase 12.

## 1. Requisitos del enunciado que cubre

- Definir indicadores de infraestructura y de servicio, con justificación.
- Monitorizar, como mínimo, la disponibilidad de la base de datos.
- Hacerlo antes de instalar las herramientas de monitorización.

## 2. Objetivo y resultado esperado

Documentar los indicadores que observaremos y medir el estado de partida de la VM. No se instala ningún componente en esta fase.

Resultado esperado: la memoria `memoria/fase12/fase12_definicion_indicadores.md` completa, y las salidas de los comandos de la sección 7 guardadas como evidencia.

## 3. Dependencias y estado previo

- Parte 1 operativa: MariaDB, `servicedesk-api`, Nginx y el cortafuegos activos.
- Acceso SSH a la VM como `uo300233`.
- Ninguna herramienta de monitorización instalada. Si ya existe alguna, hay que revisarla antes de continuar.

## 4. Requisitos de software, permisos y recursos

- Ningún paquete nuevo.
- Permiso `sudo` para `ss` (puertos en escucha).
- Recursos: no se consumen recursos adicionales; solo se ejecutan comandos de lectura.

## 5. Archivos implicados

| Archivo | Función |
|---|---|
| `memoria/fase12/fase12_definicion_indicadores.md` | Sección de la memoria con los indicadores y su justificación. |
| `documentacion_privada/USO_FASE_12.md` | Esta guía. |

No se modifica ningún fichero del código ni de la configuración.

## 6. Variables de entorno y configuración

Ninguna. La fase no requiere secretos.

## 7. Comandos de comprobación del estado de partida

Ejecutar en la VM, conectados por SSH:

```bash
# Directorio: cualquiera
free -h
df -h /
nproc
systemctl list-units --type=service --state=running --no-pager
systemctl is-active mariadb nginx servicedesk-api
sudo ss -tlnp
```

Guardar la salida en la carpeta de evidencias de la fase:

```bash
# Directorio: ~/is-trabajo-individual
mkdir -p evidencias/fase12
{
  date '+%Y-%m-%d %H:%M:%S'
  free -h
  df -h /
  nproc
  systemctl is-active mariadb nginx servicedesk-api
  sudo ss -tlnp
} > evidencias/fase12/estado_partida.txt
```

## 8. Comprobación de la disponibilidad de la base de datos

Esta fase no implementa `/health`. El comando siguiente comprueba la dependencia que el indicador necesitará en la Fase 4, mediante la API actual:

```bash
# Directorio: cualquiera
curl -s -o /dev/null -k -w "%{http_code}\n" https://127.0.0.1/api/users
```

Resultado esperado: `200`. Si la base de datos está parada, la API devuelve `503`. Para comprobarlo, hay que detener y volver a arrancar MariaDB: esta prueba se realiza en la Fase 14 (simulación de incidentes), no aquí.

## 9. Resultados esperados y criterio de aceptación

La fase se considera completa cuando:

1. La memoria de la fase contiene los tres ámbitos de indicadores con su justificación.
2. `evidencias/fase12/estado_partida.txt` existe y coincide con los valores de la memoria.
3. Los indicadores pendientes de verificación aparecen en la sección «Pendiente» de la memoria.

## 10. Logs y diagnóstico

No aplica en esta fase.

## 11. Errores habituales

- **`sudo ss` pide contraseña:** es normal. Introduce la de `uo300233`.
- **`systemctl list-units` no muestra la API:** comprueba `systemctl status servicedesk-api --no-pager`.
- **La cifra de memoria no coincide con la de la memoria:** los valores cambian con la carga. Anota la fecha y hora de cada medición.

## 12. Limpieza y reversión

No hay nada que revertir. Si quieres repetir la medición, ejecuta de nuevo los comandos y guarda la salida con otro nombre de fichero.

## 13. Riesgos y advertencias

Ninguno. Todos los comandos son de lectura.

## 14. Evidencias que conviene guardar

- `evidencias/fase12/estado_partida.txt`.
- Captura o copia de la salida de `systemctl list-units` para la memoria.