# ===== Revit NWC Export Automation =====
# Run from Task Scheduler or command line
#
# Usage:
#   .\run_export.ps1 -RevitFile "C:\Projects\Building.rvt" [-RevitVersion "2024"]
#
# This script launches Revit with the auto-export environment variable,
# the add-in exports all 3D views to NWC, then Revit closes.

param(
    [Parameter(Mandatory=$true)]
    [string]$RevitFile,

    [string]$RevitVersion = "2024",

    [string]$OutputDir = "",

    [int]$TimeoutMinutes = 30
)

# Validate
if (-not (Test-Path $RevitFile)) {
    Write-Error "File not found: $RevitFile"
    exit 1
}

$RevitExe = "C:\Program Files\Autodesk\Revit ${RevitVersion}\Revit.exe"
if (-not (Test-Path $RevitExe)) {
    Write-Error "Revit not found at: $RevitExe"
    exit 1
}

# Set output dir if provided
if ($OutputDir) {
    $env:REVIT_NWC_OUTPUT = $OutputDir
}

# Enable auto-export mode
$env:REVIT_NWC_AUTOEXPORT = "1"

Write-Host "Launching Revit ${RevitVersion} for NWC export..."
Write-Host "File: $RevitFile"

# Launch Revit minimized, wait for it to complete
$proc = Start-Process -FilePath $RevitExe -ArgumentList "`"$RevitFile`"" -NoNewWindow -PassThru

Write-Host "Waiting for Revit to complete export (timeout: ${TimeoutMinutes}min)..."
$proc.WaitForExit(($TimeoutMinutes * 60 * 1000)) | Out-Null

if (-not $proc.HasExited) {
    Write-Warning "Revit did not exit within timeout. Attempting to close..."
    $proc.Kill()
    exit 2
}

Write-Host "Revit exited with code: $($proc.ExitCode)"
exit $proc.ExitCode
