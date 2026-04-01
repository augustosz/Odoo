@echo off
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "backup.ps1"
pause
