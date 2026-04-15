#Requires -RunAsAdministrator
$ErrorActionPreference = "Stop"

$HOST.UI.RawUI.WindowTitle = "SistemaVentas POS - Instalador"
$ROOT = Split-Path -Parent $PSScriptRoot

function Write-Title { param($msg) Write-Host "`n  $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "  [!]  $msg" -ForegroundColor Yellow }
function Write-Err   { param($msg) Write-Host "  [ERR] $msg" -ForegroundColor Red; Read-Host "`n  Enter para salir"; exit 1 }
function Write-Step  { param($n,$t,$msg) Write-Host "`n  [$n/$t] $msg" -ForegroundColor White }
function Write-Div   { Write-Host "  +----------------------------------------------------+" -ForegroundColor DarkGray }

Clear-Host
Write-Div
Write-Host "  |   SISTEMAVENTAS POS - Instalacion                 |" -ForegroundColor Cyan
Write-Host "  |   Odoo 18 CE + Facturacion Electronica Argentina  |" -ForegroundColor Cyan
Write-Div

# ============================================================
# PASO 1 - WSL2
# ============================================================
Write-Step 1 5 "Verificando WSL2..."

$wslOk = $false
try { $wslOk = (wsl --status 2>&1) -match "2" -or $LASTEXITCODE -eq 0 } catch {}
if (-not $wslOk) { try { wsl --list 2>&1 | Out-Null; $wslOk = ($LASTEXITCODE -eq 0) } catch {} }

if (-not $wslOk) {
    Write-Warn "WSL2 no encontrado. Instalando..."
    dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart | Out-Null
    dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart | Out-Null
    wsl --install --no-distribution 2>&1 | Out-Null
    wsl --set-default-version 2 2>&1 | Out-Null
    Write-Warn "WSL2 instalado. REINICIAR la PC y volver a ejecutar."
    Read-Host "`n  Enter para salir"; exit 0
}
wsl --set-default-version 2 2>&1 | Out-Null
Write-Ok "WSL2 disponible."

# Limitar memoria de WSL2 para evitar que VmmemWSL consuma demasiado
$wslConfig = "$env:USERPROFILE\.wslconfig"
$wslConfigContent = "[wsl2]`nmemory=2GB`nprocessors=2`nswap=512MB"
if (-not (Test-Path $wslConfig)) {
    $wslConfigContent | Out-File -FilePath $wslConfig -Encoding ASCII
    Write-Ok "Limite de memoria WSL2 configurado (2GB)."
    wsl --shutdown 2>$null
} else {
    Write-Ok "Configuracion WSL2 ya existe ($wslConfig)."
}

# ============================================================
# PASO 2 - Docker Desktop
# ============================================================
Write-Step 2 5 "Verificando Docker..."

function Test-Docker {
    try {
        $p = Start-Process "docker" -ArgumentList "info" -Wait -PassThru `
             -RedirectStandardOutput "$env:TEMP\sv_dinfo.txt" `
             -RedirectStandardError  "$env:TEMP\sv_derr.txt"
        return $p.ExitCode -eq 0
    } catch { return $false }
}

if (-not (Test-Docker)) {
    $dockerExe = @(
        "C:\Program Files\Docker\Docker\Docker Desktop.exe",
        "$env:LOCALAPPDATA\Docker\Docker Desktop.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $dockerExe) {
        Write-Err "Docker Desktop no instalado. Instalarlo desde https://www.docker.com/products/docker-desktop"
    }

    Write-Warn "Docker no esta corriendo. Iniciando Docker Desktop..."
    Start-Process $dockerExe
    Write-Host "  Esperando Docker engine" -ForegroundColor Gray -NoNewline

    $ok = $false
    for ($i = 0; $i -lt 36; $i++) {
        Start-Sleep -Seconds 5
        Write-Host "." -NoNewline -ForegroundColor DarkGray
        if (Test-Docker) { $ok = $true; break }
    }
    Write-Host ""
    if (-not $ok) { Write-Err "Docker no respondio en 3 minutos. Abrirlo manualmente y volver a ejecutar." }
}
Write-Ok "Docker engine activo."

# ============================================================
# PASO 3 - Limpieza previa
# ============================================================
Write-Step 3 5 "Verificando instalacion previa..."
Set-Location $ROOT

$hayContenedores = & docker ps -a --format "{{.Names}}" 2>$null | Select-String "sv_odoo|sv_db|sv_nginx"
$hayVolumenes    = & docker volume ls --format "{{.Name}}" 2>$null | Select-String "sistemaventas-pos"
$runInit = $true

if ($hayContenedores -or $hayVolumenes) {
    Write-Warn "Instalacion previa detectada."
    Write-Host ""
    Write-Host "  [1] Reinstalar limpio (borra todos los datos)" -ForegroundColor Gray
    Write-Host "  [2] Actualizar contenedores (conserva datos)" -ForegroundColor Gray
    Write-Host "  [3] Cancelar" -ForegroundColor Gray
    Write-Host ""
    $op = Read-Host "  Opcion (1/2/3)"

    switch ($op) {
        "1" {
            Write-Host "  Eliminando instalacion anterior..." -ForegroundColor Yellow
            $ErrorActionPreference = "SilentlyContinue"
            docker compose down -v 2>$null
            docker rmi "sistemaventas-pos-sv_odoo" 2>$null
            $ErrorActionPreference = "Stop"
            Write-Ok "Instalacion anterior eliminada."
        }
        "2" {
            Write-Host "  Deteniendo contenedores..." -ForegroundColor Yellow
            $ErrorActionPreference = "SilentlyContinue"
            docker compose down 2>$null
            $ErrorActionPreference = "Stop"
            $runInit = $false
            Write-Ok "Contenedores detenidos. Se conservan los datos."
        }
        "3" { Write-Host "  Cancelado."; Read-Host "`n  Enter para salir"; exit 0 }
        default { Write-Err "Opcion invalida." }
    }
} else {
    Write-Ok "Sin instalacion previa."
}

# ============================================================
# PASO 4 - Build
# ============================================================
Write-Step 4 5 "Construyendo imagen Docker..."
Write-Host "  (Primera vez: 5-15 min segun internet)" -ForegroundColor DarkGray
Write-Host ""

if (-not (Test-Path "$ROOT\.env")) {
    "DB_PASSWORD=SistemaVentas_2024!" | Out-File -FilePath "$ROOT\.env" -Encoding ASCII
}

$env:DOCKER_BUILDKIT = "1"
docker compose build --no-cache
if ($LASTEXITCODE -ne 0) {
    Write-Err "Fallo el build. Ejecutar:`n  docker compose build --no-cache --progress=plain`npara ver el error detallado."
}
Write-Ok "Imagen construida."

# ============================================================
# PASO 5 - Iniciar e instalar modulos
# ============================================================
Write-Step 5 5 "Iniciando sistema e instalando modulos..."

Write-Host "  Iniciando base de datos..." -ForegroundColor Gray
docker compose up -d sv_db
if ($LASTEXITCODE -ne 0) { Write-Err "No se pudo iniciar la base de datos." }
Start-Sleep -Seconds 10

if ($runInit) {
    $modulos = "l10n_ar,l10n_ar_afipws,l10n_ar_afipws_fe"
    Write-Host ""
    Write-Host "  Instalando modulos: $modulos" -ForegroundColor Yellow
    Write-Host "  (20-40 minutos, no cerrar esta ventana)" -ForegroundColor DarkGray
    Write-Host ""

    $ErrorActionPreference = "SilentlyContinue"
    docker compose run --rm sv_odoo odoo `
        -c /etc/odoo/odoo.conf `
        --init=$modulos `
        --load-language=es_AR `
        --stop-after-init
    $exitCode = $LASTEXITCODE
    $ErrorActionPreference = "Stop"

    if ($exitCode -ne 0) {
        Write-Err "Fallo la instalacion de modulos.`n  Ver logs: docker compose logs sv_odoo"
    }
    Write-Ok "Modulos instalados."
}

Write-Host "  Iniciando sistema completo..." -ForegroundColor Gray
docker compose up -d
if ($LASTEXITCODE -ne 0) { Write-Err "No se pudieron iniciar los contenedores." }
Write-Ok "Contenedores iniciados."

Write-Host ""
Write-Host "  Esperando Odoo" -ForegroundColor Gray -NoNewline
$listo = $false
for ($i = 0; $i -lt 60; $i++) {
    Start-Sleep -Seconds 5
    Write-Host "." -NoNewline -ForegroundColor DarkGray
    try {
        $r = Invoke-WebRequest -Uri "http://localhost/web/health" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -eq 200) { $listo = $true; break }
    } catch {}
    try {
        $r = Invoke-WebRequest -Uri "http://localhost/web/login" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -lt 500) { $listo = $true; break }
    } catch {}
}
Write-Host ""

# ============================================================
# LISTO
# ============================================================
Write-Host ""
Write-Div
if ($listo) {
    Write-Host "  |         INSTALACION COMPLETADA                    |" -ForegroundColor Green
} else {
    Write-Host "  |   Odoo iniciando (puede tardar 1-2 min mas)       |" -ForegroundColor Yellow
}
Write-Div
Write-Host "  |  URL:        http://localhost                     |" -ForegroundColor Cyan
Write-Host "  |  Usuario:    admin                                |" -ForegroundColor White
Write-Host "  |  Contrasena: admin                                |" -ForegroundColor White
Write-Host "  |                                                   |" -ForegroundColor DarkGray
Write-Host "  |  IMPORTANTE: Cambiar contrasena al primer acceso  |" -ForegroundColor Yellow
Write-Div
Write-Host ""

Start-Process "http://localhost"
Write-Host "  Comandos utiles:" -ForegroundColor Gray
Write-Host "  - Ver logs:   docker compose logs -f sv_odoo" -ForegroundColor DarkGray
Write-Host "  - Detener:    docker compose down" -ForegroundColor DarkGray
Write-Host "  - Iniciar:    docker compose up -d" -ForegroundColor DarkGray
Write-Host ""
Read-Host "  Enter para cerrar"
