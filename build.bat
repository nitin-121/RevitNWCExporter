@echo off
setlocal

:: ===== Build Revit NWC Exporter =====
:: Usage: build.bat [RevitVersion]
::        build.bat 2025
:: Default: 2024
::
:: Requires: .NET Framework 4.8 SDK (Visual Studio or dotnet CLI)
:: Downloads NuGet packages on first build.
::
:: Output: src\CSharp\bin\Release\RevitNWCExporter.dll

set RV=%1
if "%RV%"=="" set RV=2024

echo === Building Revit NWC Exporter for Revit %RV% ===

:: Try dotnet first (modern)
where dotnet >nul 2>&1
if %errorlevel% equ 0 (
    echo Using dotnet CLI...
    dotnet restore "%~dp0src\CSharp\RevitNWCExporter.csproj"
    if %errorlevel% neq 0 (
        echo NuGet restore failed. Continuing with build anyway...
    )
    dotnet build "%~dp0src\CSharp\RevitNWCExporter.csproj" -c Release /p:RevitVersion=%RV%
    if %errorlevel% equ 0 goto :success
    goto :fallback
)

:: Try msbuild
:fallback
where msbuild >nul 2>&1
if %errorlevel% equ 0 (
    echo Using MSBuild...
    msbuild "%~dp0src\CSharp\RevitNWCExporter.csproj" /p:Configuration=Release /p:Platform=x64 /p:RevitVersion=%RV%
    if %errorlevel% equ 0 goto :success
)

echo.
echo ERROR: Build failed. No .NET SDK or MSBuild found.
echo Install Visual Studio Build Tools or .NET SDK.
echo https://dotnet.microsoft.com/download/dotnet-framework/net48
echo.
echo NOTE: You can still use the Python alternative without compiling:
echo   src\Python\nwc_export.py  (requires pyRevit in Revit)
exit /b 1

:success
echo.
echo Build successful!
echo Output: %~dp0src\CSharp\bin\Release\RevitNWCExporter.dll
echo.
echo Next: run deploy\install_addin.bat %RV% to install in Revit
exit /b 0
