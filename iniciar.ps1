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
try {
    $info = docker info 2>$null
    if ($LASTEXITCODE -ne 0 -or $info -match "ERROR") {
        Write-Host "  [!] Docker no esta corriendo. Iniciando Docker Desktop..." -ForegroundColor Yellow
        $dockerExe = "C:\Program Files\Docker\Docker\Docker Desktop.exe"
        if (Test-Path $dockerExe) { Start-Process $dockerExe }
        
        Write-Host "  Esperando Docker (hasta 2 minutos)..." -ForegroundColor Gray
        $ok = $false
        for ($i = 1; $i -le 20; $i++) {
            Start-Sleep -Seconds 6
            Write-Host "  ... $($i*6) segundos ..." -ForegroundColor DarkGray
            $test = docker info 2>$null
            if ($LASTEXITCODE -eq 0 -and $test -notmatch "ERROR") { $ok = $true; break }
        }
        if (-not $ok) {
            Write-Host "  [ERROR] Docker no responde. Abrir Docker Desktop manualmente y reintentar." -ForegroundColor Red
            Read-Host "`n  Presionar Enter para salir"
            exit 1
        }
    }
} catch {
    Write-Host "  [ERROR] Docker no encontrado. Ejecutar INSTALAR.bat primero." -ForegroundColor Red
    Read-Host "`n  Presionar Enter para salir"
    exit 1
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
        $r = Invoke-WebRequest -Uri "http://localhost:8069/web/health" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -eq 200) { $listo = $true; break }
    } catch { }
    try {
        $r = Invoke-WebRequest -Uri "http://localhost" -UseBasicParsing -TimeoutSec 3
        if ($r.StatusCode -lt 500) { $listo = $true; break }
    } catch { }
    if ($i % 4 -eq 0) { Write-Host "  ... $($i*5) segundos ..." -ForegroundColor DarkGray }
}

Write-Host ""
Write-Host "  [OK] Sistema corriendo en: http://localhost" -ForegroundColor Green
Write-Host ""
Start-Process "http://localhost"
Start-Sleep -Seconds 2
