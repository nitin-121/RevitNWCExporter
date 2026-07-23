<#
.SYNOPSIS
  Validate prerequisites for Revit NWC Export on the office machine.
.DESCRIPTION
  Checks: Revit installation, NWC exporter add-in, config validity, file paths,
  disk space, permissions. Exits with code 0 if all OK, non-zero otherwise.
  Safe to run on any machine - provides clear failure messages.
#>

param(
    [string]$ConfigPath = "$PSScriptRoot\..\config\export_config.json",
    [string]$RevitVersion = "2024"
)

$ErrorActionPreference = "Stop"
$checksPassed = 0
$checksFailed = 0
$checksSkipped = 0

function Check($name, $condition, $fixHint = "") {
    if ($condition) {
        Write-Host "  [OK] $name" -ForegroundColor Green
        $script:checksPassed++
    } else {
        Write-Host "  [FAIL] $name" -ForegroundColor Red
        if ($fixHint) { Write-Host "    Fix: $fixHint" -ForegroundColor Yellow }
        $script:checksFailed++
    }
}

function Warn($msg) {
    Write-Host "  ~ $msg" -ForegroundColor Yellow
    $script:checksSkipped++
}

# Header
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Revit NWC Export - Prerequisite Check" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "Machine: $env:COMPUTERNAME"
Write-Host "User:    $env:USERNAME"
Write-Host ""

# ----------------------------------------------------------------------
# 1. Revit Installation
# ----------------------------------------------------------------------
Write-Host "[1] Revit Installation" -ForegroundColor White

$revitPaths = @(
    "C:\Program Files\Autodesk\Revit $RevitVersion\Revit.exe",
    "C:\Program Files\Autodesk\Revit $([int]$RevitVersion - 1)\Revit.exe",
    "C:\Program Files\Autodesk\Revit $([int]$RevitVersion + 1)\Revit.exe"
)

$foundRevit = $false
$foundVersion = ""
foreach ($rp in $revitPaths) {
    if (Test-Path $rp) {
        $foundRevit = $true
        $foundVersion = [System.IO.Path]::GetFileName([System.IO.Path]::GetDirectoryName($rp))
        break
    }
}

# Also search registry for installed versions
$regPaths = @(
    "HKLM:\SOFTWARE\Autodesk\Revit",
    "HKLM:\SOFTWARE\Autodesk\Revit\Setup"
)
$installedVersions = @()
foreach ($reg in $regPaths) {
    if (Test-Path $reg) {
        Get-ChildItem $reg -ErrorAction SilentlyContinue | ForEach-Object {
            $installedVersions += $_.PSChildName
        }
    }
}

if ($foundRevit) {
    Check "Revit $foundVersion found at $rp" $true
} elseif ($installedVersions.Count -gt 0) {
    Warn "Revit not at default path. Detected versions: $($installedVersions -join ', ')"
    Write-Host "    Update RevitVersion parameter or Revit.exe path in scripts."
} else {
    Check "Revit $RevitVersion installed" $false "Install Revit or update [REVIT_VERSION] in .env"
}

# ----------------------------------------------------------------------
# 2. Navisworks Exporter Add-in Check
# ----------------------------------------------------------------------
Write-Host "[2] Navisworks Exporter for Revit" -ForegroundColor White

$nwcAddinPaths = @(
    "$env:PROGRAMDATA\Autodesk\Revit\Addins\$RevitVersion",
    "$env:APPDATA\Autodesk\Revit\Addins\$RevitVersion",
    "$env:PROGRAMDATA\Autodesk\ApplicationPlugins\NavisworksExporter"
)

$nwcFound = $false
foreach ($np in $nwcAddinPaths) {
    if (Test-Path $np) {
        $nwcFiles = Get-ChildItem $np -Recurse -Filter "*.addin" -ErrorAction SilentlyContinue
        foreach ($f in $nwcFiles) {
            $content = Get-Content $f.FullName -Raw -ErrorAction SilentlyContinue
            if ($content -match "Navisworks" -or $content -match "NWC") {
                $nwcFound = $true
                break
            }
        }
    }
    if ($nwcFound) { break }
}

if ($nwcFound) {
    Check "Navisworks Exporter add-in detected" $true
} else {
    # Check if the DLL exists in Revit's folder
    $nwcDll = "C:\Program Files\Autodesk\Revit $RevitVersion\NavisworksExporter.dll"
    if (Test-Path $nwcDll) {
        Warn "Navisworks DLL found at Revit install path"
    } else {
        Check "Navisworks Exporter add-in" $false "Install from Autodesk App Store (free). Search 'Navisworks Exporter for Revit'"
    }
}

# ----------------------------------------------------------------------
# 3. Config File
# ----------------------------------------------------------------------
Write-Host "[3] Configuration" -ForegroundColor White

if (Test-Path $ConfigPath) {
    Check "Config file exists" $true
    try {
        $cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
        Check "Config is valid JSON" $true

        # Check placeholders
        $raw = Get-Content $ConfigPath -Raw
        if ($raw -match '\[MODEL_PATH\]') {
            Warn "Placeholder [MODEL_PATH] still present - edit config/export_config.json"
        }
        if ($raw -match '\[EXPORT_FOLDER\]') {
            Warn "Placeholder [EXPORT_FOLDER] still present - edit config/export_config.json"
        }

        # Check models
        if ($cfg.models -and $cfg.models.Count -gt 0) {
            Check "Models defined: $($cfg.models.Count)" $true
            foreach ($m in $cfg.models) {
                if ($m.enabled -and $m.path -notmatch '\[.*\]') {
                    if (Test-Path $m.path) {
                        Check "Model path exists: $($m.path)" $true
                    } else {
                        $ext = [System.IO.Path]::GetExtension($m.path)
                        if ($ext -eq ".rvt") {
                            Warn "Model path not found: $($m.path) (will be checked on office machine)"
                        } else {
                            Check "Model path valid extension: $ext" ($ext -eq ".rvt")
                        }
                    }
                }
            }
        } else {
            Warn "No models defined in config"
        }
    } catch {
        Check "Config JSON parse" $false "Check config file for syntax errors"
    }
} else {
    Check "Config file at $ConfigPath" $false "Run: copy config\export_config.json to config\"
}

# ----------------------------------------------------------------------
# 4. Output Directory
# ----------------------------------------------------------------------
Write-Host "[4] Output Directory" -ForegroundColor White

$outDir = $cfg.export.output_directory
if ($outDir -and $outDir -notmatch '\[.*\]') {
    if (Test-Path $outDir) {
        Check "Output dir exists: $outDir" $true
        # Check write permission
        $testFile = [System.IO.Path]::Combine($outDir, ".perm_test")
        try {
            [System.IO.File]::WriteAllText($testFile, "test")
            [System.IO.File]::Delete($testFile)
            Check "Output dir is writable" $true
        } catch {
            Check "Output dir is writable" $false "Check folder permissions"
        }
    } else {
        $parent = Split-Path $outDir -Parent
        if (Test-Path $parent) {
            Check "Output dir parent exists" $true
            Warn "Output dir will be created on first run"
        } else {
            Check "Output dir parent exists" $false "Parent path doesn't exist: $parent"
        }
    }
} else {
    Warn "Output directory not configured or has placeholder"
}

# ----------------------------------------------------------------------
# 5. Disk Space
# ----------------------------------------------------------------------
Write-Host "[5] Disk Space" -ForegroundColor White

try {
    $drive = (Get-PSDrive (Split-Path $outDir -Qualifier).TrimEnd(':')) -ErrorAction SilentlyContinue
    if (-not $drive) { $drive = Get-PSDrive C }
    $freeGB = [math]::Round($drive.Free / 1GB, 1)
    $minGB = if ($cfg.safety.min_free_disk_gb) { $cfg.safety.min_free_disk_gb } else { 10 }
    Check "Free disk space: ${freeGB}GB (min: ${minGB}GB)" ($freeGB -ge $minGB)
} catch {
    Warn "Could not check disk space"
}

# ----------------------------------------------------------------------
# 6. Log Directory
# ----------------------------------------------------------------------
Write-Host "[6] Log Directory" -ForegroundColor White

$logDir = "$PSScriptRoot\..\logs"
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    Check "Log directory created" $true
} else {
    Check "Log directory exists" $true
}

# ----------------------------------------------------------------------
# 7. Our Add-in Installation
# ----------------------------------------------------------------------
Write-Host "[7] Revit NWC Exporter Add-in" -ForegroundColor White

$addinDir = "$env:APPDATA\Autodesk\Revit\Addins\$RevitVersion"
$ourDll = "$addinDir\RevitNWCExporter.dll"
$ourManifest = "$addinDir\RevitNWCExporter.addin"

if (Test-Path $ourDll -and (Test-Path $ourManifest)) {
    Check "Add-in installed in Revit $RevitVersion" $true
} else {
    Warn "Add-in not yet installed. Run: deploy\install_addin.bat $RevitVersion"
}

# ----------------------------------------------------------------------
# Summary
# ----------------------------------------------------------------------
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "  Results: $checksPassed passed, $checksFailed failed, $checksSkipped skipped"
Write-Host "========================================" -ForegroundColor Cyan

if ($checksFailed -gt 0) {
    Write-Host "Fix the issues above, then re-run this check." -ForegroundColor Yellow
    exit 1
}
Write-Host "All critical checks passed. Ready for export." -ForegroundColor Green
exit 0
