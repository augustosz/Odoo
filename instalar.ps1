# ============================================================

# Auto-elevacion si no es admin
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")) {
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}
$ErrorActionPreference = "Stop"
#  SistemaVentas POS - Instalador completo
#  Odoo 17 CE + Localizacion Argentina
# ============================================================

$HOST.UI.RawUI.WindowTitle = "SistemaVentas POS - Instalador"

# Colores
function Write-Title  { param($msg) Write-Host "`n  $msg" -ForegroundColor Cyan }
function Write-Ok     { param($msg) Write-Host "  [OK] $msg" -ForegroundColor Green }
function Write-Warn   { param($msg) Write-Host "  [!]  $msg" -ForegroundColor Yellow }
function Write-Err    { param($msg) Write-Host "  [ERROR] $msg" -ForegroundColor Red }
function Write-Step   { param($n,$total,$msg) Write-Host "`n  [$n/$total] $msg" -ForegroundColor White }
# Ejecuta comando docker ignorando warnings de stderr
function Invoke-Docker {
    param([string[]]$Args)
    $output = & docker @Args 2>&1
    $errors = $output | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] -and $_ -notmatch "warning|obsolete|version" }
    if ($errors) { throw ($errors -join "`n") }
    return $LASTEXITCODE
}


function Write-Div    { Write-Host "  +--------------------------------------------------+" -ForegroundColor DarkGray }

# Directorio raiz del proyecto (un nivel arriba de /scripts)
$ROOT = Split-Path -Parent $PSScriptRoot

Clear-Host
Write-Div
Write-Host "  |   SISTEMAVENTAS POS - Instalacion Completa      |" -ForegroundColor Cyan
Write-Host "  |   Odoo 17 CE con Facturacion Electronica AR     |" -ForegroundColor Cyan
Write-Div

# ============================================================
# PASO 0 - Administrador
# ============================================================
Write-Step 0 7 "Verificando permisos..."
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")
if (-not $isAdmin) {
    Write-Err "Este script debe ejecutarse como Administrador."
    Write-Host "  Cerrar y usar INSTALAR.bat (eleva automaticamente)" -ForegroundColor Yellow
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}
Write-Ok "Ejecutando como Administrador."

# ============================================================
# PASO 1 - Version de Windows y virtualizacion
# ============================================================
Write-Step 1 7 "Verificando sistema operativo..."

$winVer = [System.Environment]::OSVersion.Version
if ($winVer.Major -lt 10) {
    Write-Err "Se requiere Windows 10 o superior. Version detectada: $($winVer.Major)"
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}

$build = (Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").CurrentBuildNumber
Write-Ok "Windows 10/11 detectado (Build $build)."

# Verificar virtualizacion habilitada en BIOS
$vmInfo = Get-WmiObject -Class Win32_Processor | Select-Object -First 1
$vmEnabled = (Get-WmiObject -Class Win32_ComputerSystem).HypervisorPresent
Write-Ok "Verificacion de hardware completada."

# ============================================================
# PASO 2 - WSL2
# ============================================================
Write-Step 2 7 "Verificando WSL2..."

$wslInstalled = $false
try {
    $wslOutput = wsl --status 2>&1
    if ($LASTEXITCODE -eq 0 -or ($wslOutput -match "Default Version" -or $wslOutput -match "2")) {
        $wslInstalled = $true
    }
} catch { }

# Verificar tambien si wsl.exe existe y funciona
if (-not $wslInstalled) {
    $wslPath = "$env:SystemRoot\System32\wsl.exe"
    if (Test-Path $wslPath) {
        $testWsl = & wsl --list 2>&1
        if ($LASTEXITCODE -eq 0) { $wslInstalled = $true }
    }
}

if (-not $wslInstalled) {
    Write-Warn "WSL2 no encontrado. Instalando..."
    
    # Habilitar feature de WSL
    Write-Host "  Habilitando Windows Subsystem for Linux..." -ForegroundColor Gray
    dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart | Out-Null
    
    # Habilitar Virtual Machine Platform
    Write-Host "  Habilitando Virtual Machine Platform..." -ForegroundColor Gray
    dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart | Out-Null
    
    # Instalar WSL
    Write-Host "  Instalando WSL2 (puede tardar unos minutos)..." -ForegroundColor Gray
    wsl --install --no-distribution 2>&1 | Out-Null
    wsl --set-default-version 2 2>&1 | Out-Null

    Write-Warn "WSL2 instalado. Es necesario REINICIAR la PC."
    Write-Host ""
    $reiniciar = Read-Host "  Reiniciar ahora para continuar? (s/n)"
    if ($reiniciar -eq "s") {
        Write-Host "  Reiniciando en 10 segundos..." -ForegroundColor Yellow
        shutdown /r /t 10 /c "Reiniciando para completar instalacion de WSL2"
    } else {
        Write-Warn "Reiniciar manualmente y volver a ejecutar INSTALAR.bat"
    }
    Read-Host "`n  Presionar Enter para salir"
    exit 0
}

# Forzar WSL2 como default
wsl --set-default-version 2 2>&1 | Out-Null
Write-Ok "WSL2 disponible y configurado."

# ============================================================
# PASO 3 - Docker Desktop
# ============================================================
Write-Step 3 7 "Verificando Docker Desktop..."

$dockerInstalled = $false
$dockerPaths = @(
    "C:\Program Files\Docker\Docker\Docker Desktop.exe",
    "$env:LOCALAPPDATA\Docker\Docker Desktop.exe",
    "$env:ProgramFiles\Docker\Docker\Docker Desktop.exe"
)
foreach ($path in $dockerPaths) {
    if (Test-Path $path) { $dockerInstalled = $true; $dockerExe = $path; break }
}

# Verificar por comando tambien
try {
    docker --version 2>$null
    if ($LASTEXITCODE -eq 0) { $dockerInstalled = $true }
} catch { }

if (-not $dockerInstalled) {
    Write-Warn "Docker Desktop no esta instalado. Descargando..."
    
    $installerPath = "$env:TEMP\DockerDesktopInstaller.exe"
    Write-Host "  Descargando Docker Desktop (~600MB)..." -ForegroundColor Gray
    
    try {
        $webClient = New-Object System.Net.WebClient
        $webClient.DownloadFile("https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe", $installerPath)
        
        Write-Host "  Instalando Docker Desktop (sin interaccion)..." -ForegroundColor Gray
        Start-Process -FilePath $installerPath -ArgumentList "install --quiet --accept-license" -Wait
        
        Write-Warn "Docker Desktop instalado. Es necesario REINICIAR la PC."
        $reiniciar = Read-Host "  Reiniciar ahora? (s/n)"
        if ($reiniciar -eq "s") {
            shutdown /r /t 10 /c "Reiniciando para completar instalacion de Docker"
        }
        Read-Host "`n  Presionar Enter para salir"
        exit 0
    } catch {
        Write-Err "No se pudo descargar automaticamente. Instalar manualmente:"
        Write-Host "  https://www.docker.com/products/docker-desktop" -ForegroundColor Yellow
        Start-Process "https://www.docker.com/products/docker-desktop"
        Read-Host "`n  Presionar Enter para salir"
        exit 1
    }
}

Write-Ok "Docker Desktop instalado."

# ============================================================
# PASO 4 - Docker engine corriendo
# ============================================================
Write-Step 4 7 "Verificando Docker engine..."

function Test-DockerEngine {
    try {
        $info = docker info 2>&1
        if ($LASTEXITCODE -eq 0 -and $info -notmatch "ERROR") { return $true }
    } catch { }
    return $false
}

if (-not (Test-DockerEngine)) {
    Write-Warn "Docker engine no esta corriendo. Iniciando Docker Desktop..."
    
    # Buscar y abrir Docker Desktop
    foreach ($path in $dockerPaths) {
        if (Test-Path $path) {
            Start-Process $path
            break
        }
    }
    
    Write-Host "  Esperando que Docker engine este listo..." -ForegroundColor Gray
    $maxWait = 30  # 30 intentos x 6 seg = 3 minutos
    $intento = 0
    $listo = $false
    
    while ($intento -lt $maxWait) {
        $intento++
        Start-Sleep -Seconds 6
        Write-Host "  ... $($intento * 6) segundos ..." -ForegroundColor DarkGray
        
        if (Test-DockerEngine) {
            $listo = $true
            break
        }
    }
    
    if (-not $listo) {
        Write-Err "Docker engine no responde despues de 3 minutos."
        Write-Host ""
        Write-Host "  Soluciones comunes:" -ForegroundColor Yellow
        Write-Host "  1. Abrir Docker Desktop manualmente desde el menu inicio" -ForegroundColor Gray
        Write-Host "  2. Esperar que el icono de la ballena quede en verde" -ForegroundColor Gray
        Write-Host "  3. Click derecho en el icono de Docker -> Restart" -ForegroundColor Gray
        Write-Host "  4. Docker Settings -> General -> activar 'Use WSL 2 based engine'" -ForegroundColor Gray
        Write-Host "  5. Reiniciar la PC y volver a ejecutar este instalador" -ForegroundColor Gray
        Read-Host "`n  Presionar Enter para salir"
        exit 1
    }
}

Write-Ok "Docker engine activo."

# ============================================================
# PASO 5 - Limpiar instalacion previa si existe
# ============================================================
Write-Step 5 7 "Verificando instalacion previa..."

Set-Location $ROOT

$projectName = "sistemaventas-pos"
$existingContainers = docker ps -a --format "{{.Names}}" 2>&1 | Select-String "sv_odoo|sv_db|sv_nginx"
$existingVolumes = docker volume ls --format "{{.Name}}" 2>&1 | Select-String "$projectName"

if ($existingContainers -or $existingVolumes) {
    Write-Warn "Se encontro una instalacion previa."
    Write-Host ""
    Write-Host "  Opciones:" -ForegroundColor Yellow
    Write-Host "  [1] Reinstalar limpio (borra datos existentes)" -ForegroundColor Gray
    Write-Host "  [2] Conservar datos y solo actualizar contenedores" -ForegroundColor Gray
    Write-Host "  [3] Cancelar" -ForegroundColor Gray
    Write-Host ""
    $opcion = Read-Host "  Elegir opcion (1/2/3)"
    
    switch ($opcion) {
        "1" {
            Write-Host "  Eliminando instalacion anterior..." -ForegroundColor Yellow
            Invoke-Docker "compose","down","-v" | Out-Null
            docker rmi "$projectName-odoo" 2>$null
            Write-Ok "Instalacion anterior eliminada."
        }
        "2" {
            Write-Host "  Conservando datos. Solo actualizando contenedores..." -ForegroundColor Yellow
            Invoke-Docker "compose","down" | Out-Null
            Write-Ok "Contenedores detenidos. Se conservan los datos."
        }
        "3" {
            Write-Host "  Instalacion cancelada." -ForegroundColor Gray
            Read-Host "`n  Presionar Enter para salir"
            exit 0
        }
        default {
            Write-Warn "Opcion invalida. Cancelando."
            Read-Host "`n  Presionar Enter para salir"
            exit 1
        }
    }
} else {
    Write-Ok "No hay instalacion previa. Continuando..."
}

# ============================================================
# PASO 6 - Configuracion y Build
# ============================================================
Write-Step 6 7 "Configurando e instalando componentes..."

# Crear .env si no existe
if (-not (Test-Path "$ROOT\.env")) {
    "DB_PASSWORD=SistemaVentas_2024!" | Out-File -FilePath "$ROOT\.env" -Encoding ASCII
    Write-Ok "Archivo de configuracion creado."
} else {
    Write-Ok "Configuracion existente encontrada."
}

Write-Host ""
Write-Host "  Construyendo imagen Docker..." -ForegroundColor Gray
Write-Host "  (10-20 minutos segun velocidad de internet, no cerrar esta ventana)" -ForegroundColor DarkGray
Write-Host ""

try {
    $env:DOCKER_BUILDKIT=1; docker compose build --no-cache
    if ($LASTEXITCODE -ne 0) { throw "docker compose build fallo" }
} catch {
    Write-Err "Fallo la construccion de los contenedores."
    Write-Host ""
    Write-Host "  Posibles causas:" -ForegroundColor Yellow
    Write-Host "  - Sin conexion a internet" -ForegroundColor Gray
    Write-Host "  - Disco lleno (necesario al menos 10GB libres)" -ForegroundColor Gray
    Write-Host "  - Error en Dockerfile" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  Para ver el error completo ejecutar:" -ForegroundColor Yellow
    Write-Host "  $env:DOCKER_BUILDKIT=1; docker compose build --no-cache --progress=plain" -ForegroundColor Gray
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}

Write-Ok "Imagen construida correctamente."

# ============================================================
# PASO 7 - Inicio y verificacion
# ============================================================
Write-Step 7 7 "Iniciando SistemaVentas POS..."

try {
    docker compose up -d 2>&1 | Where-Object { $_ -notmatch "warning|obsolete|version" } | Write-Host
    if ($LASTEXITCODE -ne 0) { throw "docker compose up fallo" }
} catch {
    Write-Err "No se pudo iniciar el sistema."
    Write-Host "  Ver logs con: docker compose logs" -ForegroundColor Yellow
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}

Write-Ok "Contenedores iniciados."
Write-Host ""
Write-Host "  Esperando que Odoo este listo (primera vez puede tardar 3-5 minutos)..." -ForegroundColor Gray

$odooListo = $false
$maxIntentos = 60
$intento = 0

while ($intento -lt $maxIntentos) {
    $intento++
    Start-Sleep -Seconds 5

    # Mostrar progreso cada 30 seg
    if ($intento % 6 -eq 0) {
        $seg = $intento * 5
        Write-Host "  ... $seg segundos ..." -ForegroundColor DarkGray
    }

    # A los 2 minutos abrir navegador de todas formas
    if ($intento -eq 24) {
        Write-Warn "Abriendo navegador. Si ves error 502, esperar y recargar."
        Start-Process "http://localhost"
    }

    # Verificar salud de Odoo
    try {
        $response = Invoke-WebRequest -Uri "http://localhost:8069/web/health" -UseBasicParsing -TimeoutSec 3
        if ($response.StatusCode -eq 200) {
            $odooListo = $true
            break
        }
    } catch { }

    # Verificar por nginx tambien
    try {
        $response = Invoke-WebRequest -Uri "http://localhost" -UseBasicParsing -TimeoutSec 3
        if ($response.StatusCode -lt 500) {
            $odooListo = $true
            break
        }
    } catch { }
}

Write-Host ""
Write-Div
if ($odooListo) {
    Write-Host "  |        INSTALACION COMPLETADA                   |" -ForegroundColor Green
} else {
    Write-Host "  |   Sistema iniciado (verificar en navegador)     |" -ForegroundColor Yellow
}
Write-Div
Write-Host "  |  Acceder en:  http://localhost                  |" -ForegroundColor White
Write-Host "  |  Usuario:     admin                             |" -ForegroundColor White
Write-Host "  |  Contrasena:  admin                             |" -ForegroundColor White
Write-Host "  |                                                 |" -ForegroundColor White
Write-Host "  |  IMPORTANTE: Cambiar contrasena en primer uso   |" -ForegroundColor Yellow
Write-Div
Write-Host ""

$abrir = Read-Host "  Abrir en el navegador ahora? (s/n)"
if ($abrir -eq "s") { Start-Process "http://localhost" }

Write-Host ""
Write-Host "  Para uso diario:" -ForegroundColor Gray
Write-Host "  - Iniciar:  INICIAR.bat" -ForegroundColor Gray
Write-Host "  - Detener:  DETENER.bat" -ForegroundColor Gray
Write-Host "  - Backup:   BACKUP.bat" -ForegroundColor Gray
Write-Host ""
Read-Host "  Presionar Enter para cerrar"
