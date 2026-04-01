$HOST.UI.RawUI.WindowTitle = "SistemaVentas POS - Deteniendo"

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
Write-Host "  |        SISTEMAVENTAS POS - Deteniendo            |" -ForegroundColor Cyan
Write-Host "  +--------------------------------------------------+" -ForegroundColor Cyan
Write-Host ""
Write-Host "  Deteniendo contenedores (los datos se conservan)..." -ForegroundColor Gray

docker compose stop

Write-Host ""
Write-Host "  [OK] Sistema detenido. Datos conservados." -ForegroundColor Green
Write-Host "       Para volver a iniciar: INICIAR.bat" -ForegroundColor Gray
Write-Host ""
Start-Sleep -Seconds 2
