<#
.SYNOPSIS
  Create Windows Scheduled Task for nightly NWC export.
.DESCRIPTION
  Registers a scheduled task that runs run_export.ps1 at a specified time.
  Configures: daily trigger, elevated privileges, error handling.
  Safe - doesn't run anything, only schedules.

.PARAMETER TaskName
  Name in Task Scheduler (default: "Revit NWC Export")
.PARAMETER RevitFile
  Path to .rvt file to export
.PARAMETER RevitVersion
  Revit year (e.g., 2024)
.PARAMETER Time
  24h format (e.g., "23:00")
.PARAMETER ConfigPath
  Path to export_config.json
.PARAMETER WhatIf
  Show what would be created without registering
#>

param(
    [string]$TaskName = "Revit NWC Export",
    [string]$RevitFile = "",
    [string]$RevitVersion = "2024",
    [string]$Time = "23:00",
    [string]$ConfigPath = "$PSScriptRoot\..\config\export_config.json",
    [switch]$WhatIf = $false
)

$ScriptPath = "$PSScriptRoot\run_export.ps1"
$ScriptDir = Split-Path $ScriptPath -Parent

Write-Host "=====================================" -ForegroundColor Cyan
Write-Host "  Schedule Revit NWC Export"
Write-Host "=====================================" -ForegroundColor Cyan
Write-Host ""

# Validate script exists
if (-not (Test-Path $ScriptPath)) {
    Write-Error "Script not found: $ScriptPath"
    exit 1
}

# Build action arguments
$argList = "-NoProfile -ExecutionPolicy Bypass"
$argList += " -File `"$ScriptPath`""
$argList += " -ConfigPath `"$ConfigPath`""
$argList += " -RevitVersion $RevitVersion"

if ($RevitFile) {
    $argList += " -ModelPath `"$RevitFile`""
}

# Create action
$Action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument $argList -WorkingDirectory $ScriptDir

# Create daily trigger
$Trigger = New-ScheduledTaskTrigger -Daily -At $Time

# Settings
$Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -ExecutionTimeLimit (New-TimeSpan -Hours 2)

# Principal (current user, elevated)
$Principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType S4U -RunLevel Highest

# Show what would be created
Write-Host "Task configuration:" -ForegroundColor White
Write-Host "  Name:      $TaskName"
Write-Host "  Script:    $ScriptPath"
Write-Host "  Arguments: $argList"
Write-Host "  Schedule:  Daily at $Time"
Write-Host "  Run as:    $env:USERDOMAIN\$env:USERNAME (elevated)"
Write-Host ""

if ($WhatIf) {
    Write-Host "WhatIf mode - task NOT created." -ForegroundColor Yellow
    Write-Host "Run without -WhatIf to register."
    exit 0
}

# Register the task
try {
    Register-ScheduledTask -TaskName $TaskName `
        -Action $Action `
        -Trigger $Trigger `
        -Settings $Settings `
        -Principal $Principal `
        -Description "Automated NWC export from Revit. Runs run_export.ps1 with config." `
        -Force

    Write-Host "[OK] Task scheduled successfully!" -ForegroundColor Green
    Write-Host "  Task Name: $TaskName"
    Write-Host "  Runs at:   $Time daily"
    Write-Host ""
    Write-Host "To test: Run-ScheduledTask -TaskName `"$TaskName`""
    Write-Host "To edit: Open Task Scheduler -> Task Scheduler Library -> $TaskName"
    Write-Host "To remove: Unregister-ScheduledTask -TaskName `"$TaskName`" -Confirm:`$false"
}
catch {
    Write-Error "Failed to schedule task: $_"
    exit 1
}
