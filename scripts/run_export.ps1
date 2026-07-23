<#
.SYNOPSIS
  Main launcher for Revit NWC export automation.
  Validates prerequisites, then launches Revit with auto-export mode.
  Designed for scheduled execution via Windows Task Scheduler.

.DESCRIPTION
  Workflow:
    1. Load config and expand placeholders
    2. Pre-flight validation (paths, disk, permissions)
    3. Check Navisworks exporter availability
    4. Set REVIT_NWC_AUTOEXPORT=1 environment variable
    5. Launch Revit minimized with target model
    6. Wait for Revit to close (auto-export + exit)
    7. Check export results and log

.PARAMETER ConfigPath
  Path to export_config.json
.PARAMETER RevitVersion
  Revit year version (e.g., 2024, 2025)
.PARAMETER LogLevel
  DEBUG | INFO | WARN | ERROR
#>

param(
    [string]$ConfigPath = "$PSScriptRoot\..\config\export_config.json",
    [string]$RevitVersion = "",
    [string]$LogLevel = "INFO",
    [switch]$DryRun = $false,
    [switch]$SkipValidation = $false
)

# ----------------------------------------------------------------------
# Setup
# ----------------------------------------------------------------------
$ScriptDir = Split-Path $PSScriptRoot -Parent
$LogDir = "$ScriptDir\logs"
$LogFile = "$LogDir\nwc_export_$(Get-Date -Format 'yyyyMMdd').log"

if (-not (Test-Path $LogDir)) { New-Item -ItemType Directory -Path $LogDir -Force | Out-Null }

function Write-Log($msg, $level = "INFO") {
    $ts = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "[$ts] [$level] $msg"
    Add-Content -Path $LogFile -Value $line
    if ($level -eq "ERROR") { Write-Host $line -ForegroundColor Red }
    elseif ($level -eq "WARN") { Write-Host $line -ForegroundColor Yellow }
    else { Write-Host $line }
}

# ----------------------------------------------------------------------
# 1. Load config
# ----------------------------------------------------------------------
Write-Log "=== NWC Export started ==="

if (-not (Test-Path $ConfigPath)) {
    Write-Log "Config not found: $ConfigPath" "ERROR"
    exit 1
}

try {
    $cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
    Write-Log "Config loaded: $ConfigPath"
} catch {
    Write-Log "Failed to parse config: $_" "ERROR"
    exit 1
}

# Resolve Revit version
if (-not $RevitVersion) {
    # Try to read from .env
    $envFile = "$ScriptDir\.env"
    if (Test-Path $envFile) {
        $envContent = Get-Content $envFile
        foreach ($line in $envContent) {
            if ($line -match '^REVIT_VERSION=(.*)') {
                $RevitVersion = $matches[1].Trim()
            }
        }
    }
}
if (-not $RevitVersion) { $RevitVersion = "2024" }
Write-Log "Target Revit version: $RevitVersion"

# ----------------------------------------------------------------------
# 2. Validate prerequisites (unless skipped)
# ----------------------------------------------------------------------
if (-not $SkipValidation) {
    Write-Log "Running prerequisite validation..."
    $validationResult = & "$PSScriptRoot\validate_prerequisites.ps1" -ConfigPath $ConfigPath -RevitVersion $RevitVersion 2>&1
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        Write-Log "Prerequisite validation failed. Aborting." "ERROR"
        Write-Log ($validationResult | Out-String) "WARN"
        exit 2
    }
    Write-Log "Prerequisite validation passed."
}

# ----------------------------------------------------------------------
# 3. Process models
# ----------------------------------------------------------------------
$models = $cfg.models | Where-Object { $_.enabled }

if (-not $models -or $models.Count -eq 0) {
    Write-Log "No enabled models found in config." "ERROR"
    exit 3
}

Write-Log "Models to process: $($models.Count)"

# Check disk space
$outDir = $cfg.export.output_directory
if (-not $outDir -or $outDir -match '\[.*\]') {
    Write-Log "Output directory not configured (placeholder found)." "WARN"
    $outDir = "$ScriptDir\NWC_Exports"
}

$drive = (Get-PSDrive ($outDir[0]) -ErrorAction SilentlyContinue)
if ($drive) {
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    $minGB = if ($cfg.safety.min_free_disk_gb) { $cfg.safety.min_free_disk_gb } else { 10 }
    Write-Log "Free disk: ${freeGB}GB (min: ${minGB}GB)"
    if ($freeGB -lt $minGB) {
        Write-Log "Insufficient disk space (${freeGB}GB < ${minGB}GB)" "ERROR"
        exit 5
    }
}

if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
    Write-Log "Created output directory: $outDir"
}

# ----------------------------------------------------------------------
# 4. Dry-run mode (skip actual Revit launch)
# ----------------------------------------------------------------------
if ($DryRun) {
    Write-Log "DRY RUN - would launch Revit for the following:"
    foreach ($m in $models) {
        Write-Log "  $($m.path) -> $outDir"
    }
    Write-Log "Dry run complete. Set DryRun=`$false for actual export."
    exit 0
}

# ----------------------------------------------------------------------
# 5. Launch Revit for each model
# ----------------------------------------------------------------------
$revitExe = "C:\Program Files\Autodesk\Revit $RevitVersion\Revit.exe"
if (-not (Test-Path $revitExe)) {
    Write-Log "Revit not found: $revitExe" "ERROR"
    exit 6
}

$overallResult = 0

foreach ($m in $models) {
    $modelPath = $m.path
    $modelName = if ($m.name) { $m.name } else { [System.IO.Path]::GetFileNameWithoutExtension($modelPath) }

    if (-not (Test-Path $modelPath)) {
        Write-Log "Model not found: $modelPath (skipping)" "WARN"
        continue
    }

    Write-Log "Processing: $modelName"

    # Set environment variable for auto-export
    $env:REVIT_NWC_AUTOEXPORT = "1"
    $env:REVIT_NWC_CONFIG = $ConfigPath

    $timeoutMinutes = if ($cfg.safety.max_export_time_minutes) { $cfg.safety.max_export_time_minutes } else { 60 }
    Write-Log "Launching Revit with: $modelPath (timeout: ${timeoutMinutes}min)"

    try {
        # Launch Revit minimized
        $proc = Start-Process -FilePath $revitExe -ArgumentList "`"$modelPath`"" -WindowStyle Minimized -PassThru

        # Wait for Revit to complete (it auto-exits after export)
        $completed = $proc.WaitForExit($timeoutMinutes * 60 * 1000)

        if (-not $completed) {
            Write-Log "Revit did not exit within ${timeoutMinutes}min timeout." "WARN"
            $proc.Kill()
            $overallResult = 7
        } else {
            Write-Log "Revit exited with code: $($proc.ExitCode)"
        }
    } catch {
        Write-Log "Failed to launch Revit: $_" "ERROR"
        $overallResult = 8
    } finally {
        Remove-Item Env:REVIT_NWC_AUTOEXPORT -ErrorAction SilentlyContinue
        Remove-Item Env:REVIT_NWC_CONFIG -ErrorAction SilentlyContinue
    }
}

# ----------------------------------------------------------------------
# 6. Check results
# ----------------------------------------------------------------------
if (Test-Path $outDir) {
    $nwcFiles = Get-ChildItem $outDir -Filter "*.nwc" -ErrorAction SilentlyContinue
    if ($nwcFiles) {
        Write-Log "NWC files found: $($nwcFiles.Count)"
        foreach ($f in $nwcFiles) {
            Write-Log "  $($f.Name) ($([math]::Round($f.Length / 1KB)) KB)"
        }
    } else {
        Write-Log "No NWC files found in output directory." "WARN"
    }
}

Write-Log "=== NWC Export finished (exit code: $overallResult) ==="
exit $overallResult
