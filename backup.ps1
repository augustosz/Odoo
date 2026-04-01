$HOST.UI.RawUI.WindowTitle = "SistemaVentas POS - Backup"

# Auto-elevacion si no es admin
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]"Administrator")) {
    Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}
$ErrorActionPreference = "Stop"
$ROOT = Split-Path -Parent $PSScriptRoot
Set-Location $ROOT

Write-Host ""
Write-Host "  +--------------------------------------------------+" -ForegroundColor Cyan
Write-Host "  |        SISTEMAVENTAS POS - Backup                |" -ForegroundColor Cyan
Write-Host "  +--------------------------------------------------+" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path "backups")) { New-Item -ItemType Directory -Path "backups" | Out-Null }

$fecha = Get-Date -Format "yyyy-MM-dd_HHmm"
$sqlFile = "backups\odoo_$fecha.sql"
$zipFile = "backups\backup_$fecha.zip"

Write-Host "  Generando backup de la base de datos..." -ForegroundColor Gray

try {
    docker compose exec -T db pg_dump -U odoo odoo > $sqlFile
    if ($LASTEXITCODE -ne 0 -or (Get-Item $sqlFile).Length -lt 1000) {
        throw "Backup vacio o fallido"
    }
} catch {
    Write-Host "  [ERROR] No se pudo generar el backup." -ForegroundColor Red
    Write-Host "  Verificar que el sistema este iniciado (INICIAR.bat)" -ForegroundColor Yellow
    if (Test-Path $sqlFile) { Remove-Item $sqlFile }
    Read-Host "`n  Presionar Enter para salir"
    exit 1
}

Compress-Archive -Path $sqlFile -DestinationPath $zipFile -Force
Remove-Item $sqlFile

$size = [math]::Round((Get-Item $zipFile).Length / 1MB, 2)
Write-Host ""
Write-Host "  [OK] Backup guardado: $zipFile ($size MB)" -ForegroundColor Green
Write-Host ""
Write-Host "  Recomendacion: copiar a USB o Google Drive." -ForegroundColor Gray
Write-Host ""
Read-Host "  Presionar Enter para cerrar"
