@echo off
:: Corre el instalador EN ESTA MISMA VENTANA - nunca se cierra
:: Usar este archivo si INSTALAR.bat se cierra sin mostrar nada

cd /d "%~dp0"
echo.
echo Ejecutando instalador en modo debug...
echo Si ves un error abajo, copialo y envialo a soporte.
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "instalar.ps1"

echo.
echo === FIN DEL SCRIPT (codigo de salida: %errorLevel%) ===
echo.
cmd /k
