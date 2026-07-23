@echo off
setlocal

:: ===== Install Revit NWC Exporter Add-in =====
:: Usage: install_addin.bat [RevitVersion]
::        install_addin.bat 2025
:: Default: Revit 2024
::
:: Copies DLL + manifest to Revit Addins folder.
:: Then run: scripts\run_export.ps1 to test.

set RV=%1
if "%RV%"=="" set RV=2024

set ADDIN_DIR=%APPDATA%\Autodesk\Revit\Addins\%RV%
set SRC_DIR=%~dp0..\src\CSharp\bin\Release

if not exist "%ADDIN_DIR%" mkdir "%ADDIN_DIR%"

:: Find the compiled DLL
if exist "%SRC_DIR%\RevitNWCExporter.dll" (
    copy /Y "%SRC_DIR%\RevitNWCExporter.dll" "%ADDIN_DIR%\" || exit /b 1
    echo Copied: RevitNWCExporter.dll
) else (
    echo WARNING: Compiled DLL not found at %SRC_DIR%
    echo Run build.bat first to compile the add-in.
    echo Copying fallback add-in manifest only...
)

:: Copy add-in manifest
copy /Y "%~dp0..\src\CSharp\RevitNWCExporter.addin" "%ADDIN_DIR%\" || exit /b 1

:: Copy config
copy /Y "%~dp0..\config\export_config.json" "%ADDIN_DIR%\" 2>nul

echo.
echo Installed to: %ADDIN_DIR%
echo.
echo Files:
dir "%ADDIN_DIR%\RevitNWCExporter.*"
echo.
echo Next: Start Revit and check for "NWC" ribbon panel.
echo Or run: scripts\run_export.ps1 for scheduled export.
exit /b 0
