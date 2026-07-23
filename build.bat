@echo off
setlocal

:: ===== Build Revit NWC Exporter =====
:: Requires: .NET Framework 4.8 SDK (or Visual Studio)
:: Usage:    build.bat [RevitVersion]
::           build.bat 2025

set RV=%1
if "%RV%"=="" set RV=2024

echo === Building Revit NWC Exporter for Revit %RV% ===

:: Find dotnet or msbuild
where dotnet >nul 2>&1
if %errorlevel% equ 0 (
    echo Using dotnet...
    dotnet build "%~dp0src\RevitNWCExporter.csproj" -c Release -p:RevitVersion=%RV%
    goto :copy
)

:: Fallback to msbuild
where msbuild >nul 2>&1
if %errorlevel% equ 0 (
    echo Using msbuild...
    msbuild "%~dp0src\RevitNWCExporter.csproj" /p:Configuration=Release /p:Platform=x64 /p:RevitVersion=%RV%
    goto :copy
)

echo ERROR: Neither dotnet nor msbuild found.
echo Install .NET Framework SDK or Visual Studio Build Tools.
exit /b 1

:copy
set OUT=%~dp0dist
if not exist "%OUT%" mkdir "%OUT%"
copy /Y "%~dp0src\bin\Release\RevitNWCExporter.dll" "%OUT%\" >nul
copy /Y "%~dp0config\export_config.json" "%OUT%\" >nul
copy /Y "%~dp0scripts\RevitNWCExporter.addin" "%OUT%\" >nul
echo Build complete: %OUT%
exit /b 0
