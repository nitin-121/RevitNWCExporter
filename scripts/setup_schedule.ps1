# ===== Schedule Revit NWC Export =====
# Creates a Windows Scheduled Task for nightly NWC export
#
# Usage:
#   .\setup_schedule.ps1 -RevitFile "D:\Projects\Building.rvt" -TaskName "Nightly NWC Export" -Time "23:00" [-RevitVersion "2024"]

param(
    [Parameter(Mandatory=$true)]
    [string]$RevitFile,

    [string]$TaskName = "Revit NWC Export",

    [string]$Time = "23:00",

    [string]$RevitVersion = "2024",

    [string]$Frequency = "daily",

    [string]$OutputDir = ""
)

$ScriptPath = Join-Path $PSScriptRoot "run_export.ps1"

# Build arguments
$Args = "-RevitFile `"$RevitFile`" -RevitVersion $RevitVersion"
if ($OutputDir) {
    $Args += " -OutputDir `"$OutputDir`""
}

# Create scheduled task action
$Action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-NoProfile -ExecutionPolicy Bypass -File `"$ScriptPath`" $Args"

# Create trigger
$Trigger = New-ScheduledTaskTrigger -Daily -At $Time

# Create principal (run as current user)
$Principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U -RunLevel Highest

# Register the task
Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Principal $Principal -Description "Automated NWC export from Revit" -Force

Write-Host "Scheduled task '$TaskName' created."
Write-Host "Runs at $Time $Frequency, script: $ScriptPath"
Write-Host ""
Write-Host "NOTE: Ensure the Navisworks Exporter for Revit is installed."
Write-Host "The Revit NWC Exporter add-in must be installed (run install_addin.bat)."
