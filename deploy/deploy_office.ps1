<#
.SYNOPSIS
  Full deployment script for office machine.
  Validates environment, copies files, installs add-in, sets up schedule.
.DESCRIPTION
  Run this on the office machine after cloning the repo.
  Guides you through: prerequisites check → config edit → build → install → schedule.

.PARAMETER RevitVersion
  Revit year installed on office machine (e.g., 2024, 2025)
.PARAMETER AutoInstall
  Skip prompts and run all steps
#>

param(
    [string]$RevitVersion = "",
    [switch]$AutoInstall = $false
)

$RepoRoot = Split-Path $PSScriptRoot -Parent

Write-Host @"

╔════════════════════════════════════════════════╗
║     Revit NWC Exporter — Office Deployment     ║
╚════════════════════════════════════════════════╝

This will:
  1. Check prerequisites (Revit, NWC add-in, disk space)
  2. Guide you through config setup
  3. Build the add-in (if .NET SDK available)
  4. Install into Revit Addins folder
  5. Create scheduled task

"@

# Step 1: Validate
Write-Host "[1/5] Prerequisite validation" -ForegroundColor Cyan
$validationResult = & "$RepoRoot\scripts\validate_prerequisites.ps1" -RevitVersion $RevitVersion
if ($LASTEXITCODE -ne 0) {
    if (-not $AutoInstall) {
        $continue = Read-Host "Prerequisites not met. Continue anyway? (y/N)"
        if ($continue -ne "y") { exit 1 }
    }
}

# Step 2: Config
Write-Host "[2/5] Configuration" -ForegroundColor Cyan
$configPath = "$RepoRoot\config\export_config.json"
Write-Host "Edit $configPath with your model paths and export settings."
Write-Host "Placeholders to replace: [MODEL_PATH], [EXPORT_FOLDER], [MODEL_NAME]"
if (-not $AutoInstall) {
    pause "Press Enter after editing config..."
}

# Step 3: Build
Write-Host "[3/5] Building add-in" -ForegroundColor Cyan
$buildResult = & "$RepoRoot\build.bat" $RevitVersion 2>&1
if ($LASTEXITCODE -eq 0) {
    Write-Host "Build successful." -ForegroundColor Green
} else {
    Write-Host "Build failed. You can still use the Python alternative." -ForegroundColor Yellow
    Write-Host "Python script: src\Python\nwc_export.py (requires pyRevit)"
}

# Step 4: Install
Write-Host "[4/5] Installing add-in" -ForegroundColor Cyan
& "$RepoRoot\deploy\install_addin.bat" $RevitVersion

# Step 5: Schedule
Write-Host "[5/5] Schedule setup" -ForegroundColor Cyan
$schedule = Read-Host "Create scheduled task? (Y/n)"
if ($schedule -ne "n") {
    $taskName = Read-Host "Task name [Revit NWC Export]"
    if (-not $taskName) { $taskName = "Revit NWC Export" }
    $taskTime = Read-Host "Run time (24h) [23:00]"
    if (-not $taskTime) { $taskTime = "23:00" }

    & "$RepoRoot\scripts\setup_schedule.ps1" -TaskName $taskName -Time $taskTime -RevitVersion $RevitVersion
}

Write-Host @"

╔════════════════════════════════════════════════╗
║  Deployment complete!                           ║
║                                                 ║
║  Next steps:                                    ║
║  - Run dry-run: scripts\test_dry_run.ps1       ║
║  - Test export: scripts\run_export.ps1         ║
║  - Check Task Scheduler for scheduled task     ║
║  - View logs in: logs\                          ║
╚════════════════════════════════════════════════╝

"@ -ForegroundColor Cyan
