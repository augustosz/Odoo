# SistemaVentas POS — Odoo 18 CE + Facturación Electrónica Argentina

Sistema de gestión de ventas basado en **Odoo 18 Community Edition** con soporte completo para **facturación electrónica AFIP/ARCA** para Argentina.

## Que incluye

- Odoo 18 CE corriendo en Docker
- Localización Argentina (`l10n_ar`)
- Facturación electrónica AFIP vía webservices (`l10n_ar_afipws`, `l10n_ar_afipws_fe`)
- Nginx como proxy reverso (acceso por puerto 80)
- PostgreSQL como base de datos
- Scripts de instalación, inicio, detención y backup para Windows

## Requisitos

- Windows 10/11
- WSL2 (el instalador lo configura automáticamente)
- Docker Desktop (el instalador lo detecta y lo inicia)
- Conexión a internet (solo en la instalación)

## Scripts

| Script | Descripción |
|---|---|
| `INSTALAR.bat` | Instalación completa: WSL2, Docker, build de imagen, módulos AFIP |
| `INICIAR.bat` | Inicia Docker si no está corriendo y levanta los contenedores |
| `DETENER.bat` | Detiene todos los contenedores |
| `BACKUP.bat` | Genera un backup de la base de datos |
| `DEBUG.bat` | Muestra logs en tiempo real del contenedor Odoo |
| `TEST.bat` | Prueba de conectividad con AFIP |

## Instalación

1. Ejecutar `INSTALAR.bat` como administrador
2. Seguir las instrucciones en pantalla
3. Al finalizar, el sistema abre automaticamente en `http://localhost`

**Usuario:** `admin`  
**Contraseña:** `admin` (cambiar al primer acceso)

## Uso diario

Ejecutar `INICIAR.bat` — inicia Docker si es necesario y levanta el sistema.

## Facturación electrónica

Para configurar la facturación electrónica con AFIP:

1. Ir a **AFIP Web Services → Certificates → Nuevo**
2. Completar datos de la empresa y hacer clic en **Confirm**
3. Generar el CSR con **Create Certificate Request** y descargarlo
4. Subir el `.csr` en el portal de ARCA ([auth.afip.gob.ar](https://auth.afip.gob.ar))
5. Descargar el `.crt` que devuelve ARCA y cargarlo en Odoo
6. Configurar el diario de ventas con el número de Punto de Venta AFIP
7. Verificar con el botón **Dummy Test** en el diario

## Errores conocidos y soluciones

Ver el historial de errores y fixes aplicados durante la implementación en los commits del repositorio.

## Tecnologías

- [Odoo 18 Community](https://github.com/odoo/odoo)
- [ingadhoc/odoo-argentina-ce](https://github.com/ingadhoc/odoo-argentina-ce)
- [ingadhoc/pyafipws](https://github.com/ingadhoc/pyafipws)
- Docker + Docker Compose
- PostgreSQL 15
- Nginx
