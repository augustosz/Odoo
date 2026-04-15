$HOST.UI.RawUI.WindowTitle = "SistemaVentas POS - Iniciando"

# Auto-elevacion si no es admin
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")) {
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}
$ErrorActionPreference = "Stop"
$ROOT = Split-Path -Parent $PSScriptRoot

Write-Host ""
Write-Host "  +--------------------------------------------------+" -ForegroundColor Cyan
Write-Host "  |        SISTEMAVENTAS POS - Iniciando             |" -ForegroundColor Cyan
Write-Host "  +--------------------------------------------------+" -ForegroundColor Cyan
Write-Host ""

# Verificar Docker engine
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
        Write-Host "  [ERROR] Docker Desktop no esta instalado. Ejecutar INSTALAR.bat primero." -ForegroundColor Red
        Read-Host "`n  Presionar Enter para salir"
        exit 1
    }

    Write-Host "  [!] Docker no esta corriendo. Iniciando Docker Desktop..." -ForegroundColor Yellow
    Start-Process $dockerExe

    Write-Host "  Esperando Docker (hasta 3 minutos)..." -ForegroundColor Gray -NoNewline
    $ok = $false
    for ($i = 0; $i -lt 36; $i++) {
        Start-Sleep -Seconds 5
        Write-Host "." -NoNewline -ForegroundColor DarkGray
        if (Test-Docker) { $ok = $true; break }
    }
    Write-Host ""
    if (-not $ok) {
        Write-Host "  [ERROR] Docker no respondio. Abrir Docker Desktop manualmente y reintentar." -ForegroundColor Red
        Read-Host "`n  Presionar Enter para salir"
        exit 1
    }
    Write-Host "  [OK] Docker engine activo." -ForegroundColor Green
}

Set-Location $ROOT
Write-Host "  Iniciando contenedores..." -ForegroundColor Gray
docker compose up -d

if ($LASTEXITCODE -ne 0) {
    Write-Host "  [ERROR] No se pudo iniciar. Ejecutar INSTALAR.bat si es primera vez." -ForegroundColor Red
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}

Write-Host "  Esperando que Odoo este listo..." -ForegroundColor Gray
$listo = $false
for ($i = 1; $i -le 24; $i++) {
    Start-Sleep -Seconds 5
    try {
        $r = Invoke-WebRequest -Uri "http://localhost/web/health" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -eq 200) { $listo = $true; break }
    } catch { }
    try {
        $r = Invoke-WebRequest -Uri "http://localhost/web/login" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -lt 500) { $listo = $true; break }
    } catch { }
    if ($i % 4 -eq 0) { Write-Host "  ... $($i*5) segundos ..." -ForegroundColor DarkGray }
}

Write-Host ""
Write-Host "  [OK] Sistema corriendo en: http://localhost" -ForegroundColor Green
Write-Host ""
Start-Process "http://localhost"
Start-Sleep -Seconds 2
