# prueba_carga.ps1: rampa de carga de la Fase 9 (global 20).
# Ejecutar en el PC con Windows, en la carpeta donde está hey.exe.
param(
    [string]$Url = "https://156.35.165.4/api/incidents",
    [int[]]$Niveles = @(1, 5, 10, 20, 40),
    [int]$Duracion = 60,   # segundos de cada escalón
    [int]$Pausa = 60       # reposo entre escalones, para que Prometheus registre la vuelta a la calma
)

# Creamos la carpeta de evidencias con marca temporal.
$stamp = Get-Date -Format "yyyyMMdd_HHmmss"
$dir = "evidencias\fase20_$stamp"
New-Item -ItemType Directory -Path $dir | Out-Null
$marcas = "$dir\marcas.txt"

"Inicio: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Tee-Object $marcas

foreach ($c in $Niveles) {
    # Registramos la hora de inicio del escalón para localizarlo en Grafana.
    "Escalon c=$c inicio: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Add-Content $marcas

    # Lanzamos hey con c conexiones concurrentes durante Duracion segundos.
    .\hey.exe -c $c -z "${Duracion}s" -t 10 $Url | Tee-Object "$dir\hey_c$c.txt"

    "Escalon c=$c fin: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Add-Content $marcas

    # Leemos la distribución de códigos HTTP de hey y calculamos la proporción de 5xx.
    $texto = Get-Content "$dir\hey_c$c.txt" -Raw
    $total = 0
    $err5 = 0
    foreach ($m in [regex]::Matches($texto, '\[(\d{3})\]\s+(\d+) responses')) {
        $total += [int]$m.Groups[2].Value
        if ($m.Groups[1].Value -like '5*') { $err5 += [int]$m.Groups[2].Value }
    }

    # Criterio de parada: más del 5 % de errores 5xx. No seguimos subiendo la carga.
    if ($total -gt 0 -and ($err5 / $total) -gt 0.05) {
        "PARADA en c=${c}: mas del 5 % de 5xx" | Add-Content $marcas
        break
    }

    # Esperamos antes del siguiente escalón, salvo tras el último.
    if ($c -ne $Niveles[-1]) { Start-Sleep -Seconds $Pausa }
}

"Fin: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')" | Add-Content $marcas