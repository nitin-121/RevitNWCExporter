@echo off
setlocal

:: ===== Install Revit NWC Exporter Add-in =====
:: Usage: install_addin.bat [RevitVersion]
::        install_addin.bat 2025
:: Default: Revit 2024

set RV=%1
if "%RV%"=="" set RV=2024

set ADDIN_DIR=%APPDATA%\Autodesk\Revit\Addins\%RV%
set SRC_DIR=%~dp0..\dist

if not exist "%SRC_DIR%" (
    echo Run build.bat first to create dist\ folder.
    exit /b 1
)

if not exist "%ADDIN_DIR%" mkdir "%ADDIN_DIR%"

copy /Y "%SRC_DIR%\RevitNWCExporter.dll" "%ADDIN_DIR%\" || exit /b 1
copy /Y "%SRC_DIR%\RevitNWCExporter.addin" "%ADDIN_DIR%\" || exit /b 1
copy /Y "%SRC_DIR%\export_config.json" "%ADDIN_DIR%\" || exit /b 1

echo Installed to: %ADDIN_DIR%
echo Start Revit and find "Export NWC" button on "NWC" ribbon panel.
exit /b 0
