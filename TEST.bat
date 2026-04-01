@echo off
cd /d "%~dp0.."
echo.
echo ============================================
echo  DIAGNOSTICO SISTEMAVENTAS POS
echo ============================================
echo.

echo [1] Usuario actual:
whoami
echo.

echo [2] Permisos de administrador:
net session >nul 2>&1
if %errorLevel% equ 0 (echo  SI - tiene admin) else (echo  NO - sin admin)
echo.

echo [3] Version de Windows:
ver
echo.

echo [4] PowerShell version:
powershell -Command "$PSVersionTable.PSVersion"
echo.

echo [5] WSL:
wsl --status 2>&1
echo.

echo [6] Docker instalado:
docker --version 2>&1
echo.

echo [7] Docker engine:
docker info 2>&1
echo.

echo [8] Archivos del proyecto:
dir /b "%~dp0.."
echo.

echo [9] Ejecutando instalar.ps1 con verbose:
powershell -NoProfile -ExecutionPolicy Bypass -Command "& { $VerbosePreference='Continue'; & '%~dp0instalar.ps1' }" 2>&1
echo.

echo ============================================
echo  FIN DIAGNOSTICO
echo ============================================
echo.
cmd /k
