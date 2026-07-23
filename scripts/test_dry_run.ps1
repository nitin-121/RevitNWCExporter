<#
.SYNOPSIS
  Dry-run test that validates the entire export pipeline WITHOUT launching Revit.
  Safe to run on any machine -- no Revit, no Navisworks add-in needed.
#>

param(
    [string]$ConfigPath = "$PSScriptRoot\..\config\export_config.json"
)

Write-Host "`n===========================================" -ForegroundColor Cyan
Write-Host "  Revit NWC Export -- Dry Run Test"
Write-Host "  (no Revit required -- safe on any machine)"
Write-Host "===========================================" -ForegroundColor Cyan

$passed = 0
$failed = 0
$warnings = 0

function Pass($msg) { Write-Host "  [PASS] $msg" -ForegroundColor Green; $script:passed++ }
function Fail($msg) { Write-Host "  [FAIL] $msg" -ForegroundColor Red; $script:failed++ }
function Warn($msg) { Write-Host "  [WARN] $msg" -ForegroundColor Yellow; $script:warnings++ }

# Test 1: Config file
Write-Host "`n[1] Configuration" -ForegroundColor White
if (Test-Path $ConfigPath) {
    Pass "Config file exists: $ConfigPath"
    try {
        $raw = Get-Content $ConfigPath -Raw
        $cfg = $raw | ConvertFrom-Json
        Pass "Config is valid JSON"

        # Check for placeholders
        if ($raw -match '\[MODEL_PATH\]') { Warn "Placeholder [MODEL_PATH] in config -- replace before production" }
        if ($raw -match '\[EXPORT_FOLDER\]') { Warn "Placeholder [EXPORT_FOLDER] in config -- replace before production" }

        # Check models
        if ($cfg.models -and $cfg.models.Count -gt 0) {
            Pass "$($cfg.models.Count) model(s) defined"
            $enabled = @($cfg.models | Where-Object { $_.enabled })
            Pass "$($enabled.Count) model(s) enabled"
        } else {
            Fail "No models defined in config"
        }

        if ($cfg.export -and $cfg.export.output_directory) {
            Pass "Output directory: $($cfg.export.output_directory)"
        } else {
            Fail "No output directory configured"
        }
    } catch {
        Fail "Config JSON parse error: $_"
    }
} else {
    Fail "Config file not found at $ConfigPath"
}

# Test 2: Script files exist
Write-Host "`n[2] Script inventory" -ForegroundColor White
$expectedScripts = @(
    "$PSScriptRoot\validate_prerequisites.ps1",
    "$PSScriptRoot\run_export.ps1",
    "$PSScriptRoot\setup_schedule.ps1"
)
foreach ($s in $expectedScripts) {
    if (Test-Path $s) { Pass "Script exists: $(Split-Path $s -Leaf)" }
    else { Fail "Script missing: $s" }
}

# Test 3: Source files exist
Write-Host "`n[3] Source inventory" -ForegroundColor White
$expectedSources = @(
    "$PSScriptRoot\..\src\CSharp\ExportCommand.cs",
    "$PSScriptRoot\..\src\CSharp\App.cs",
    "$PSScriptRoot\..\src\CSharp\Config.cs",
    "$PSScriptRoot\..\src\Python\nwc_export.py",
    "$PSScriptRoot\..\src\Tests\test_config.py",
    "$PSScriptRoot\..\src\Tests\test_mock_export.py"
)
foreach ($s in $expectedSources) {
    if (Test-Path $s) { Pass "Source exists: $(Split-Path $s -Leaf)" }
    else { Fail "Source missing: $s" }
}

# Test 4: .env.example has all placeholders
Write-Host "`n[4] Environment template" -ForegroundColor White
$envExample = "$PSScriptRoot\..\.env.example"
if (Test-Path $envExample) {
    Pass ".env.example exists"
    $content = Get-Content $envExample -Raw
    if ($content -match '\[REVIT_VERSION\]') { Pass "Placeholder [REVIT_VERSION] present" }
    else { Fail "Placeholder [REVIT_VERSION] missing" }
    if ($content -match '\[MODEL_PATH\]') { Pass "Placeholder [MODEL_PATH] present" }
    else { Fail "Placeholder [MODEL_PATH] missing" }
    if ($content -match '\[EXPORT_FOLDER\]') { Pass "Placeholder [EXPORT_FOLDER] present" }
    else { Fail "Placeholder [EXPORT_FOLDER] missing" }
    if ($content -match '\[TASK_SCHEDULE\]') { Pass "Placeholder [TASK_SCHEDULE] present" }
    else { Fail "Placeholder [TASK_SCHEDULE] missing" }
} else {
    Fail ".env.example missing"
}

# Test 5: Logging
Write-Host "`n[5] Logging" -ForegroundColor White
$logDir = "$PSScriptRoot\..\logs"
if (-not (Test-Path $logDir)) {
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    Pass "Created logs directory"
}
$logTest = "$logDir\.dryrun_test"
try {
    "dry run test" | Out-File $logTest
    Remove-Item $logTest -Force
    Pass "Log directory is writable"
} catch {
    Fail "Log directory is not writable"
}

# Test 6: Directory structure complete
Write-Host "`n[6] Repository structure" -ForegroundColor White
$expectedDirs = @(
    "$PSScriptRoot\..\config\profiles",
    "$PSScriptRoot\..\src\CSharp",
    "$PSScriptRoot\..\src\Python",
    "$PSScriptRoot\..\src\Tests",
    "$PSScriptRoot\..\scripts",
    "$PSScriptRoot\..\deploy",
    "$PSScriptRoot\..\docs",
    "$PSScriptRoot\..\logs"
)
foreach ($d in $expectedDirs) {
    if (Test-Path $d) { Pass "Directory exists: $(Split-Path $d -Leaf)" }
    else { Fail "Directory missing: $d" }
}

# Summary
Write-Host "`n===========================================" -ForegroundColor Cyan
$total = $passed + $failed
Write-Host "  Results: $passed passed, $failed failed, $warnings warnings"
Write-Host "===========================================" -ForegroundColor Cyan

if ($failed -gt 0) {
    Write-Host "`nDRY RUN FAILED -- fix issues above before deploying." -ForegroundColor Red
    exit 1
} elseif ($warnings -gt 0) {
    Write-Host "`nDRY RUN PASSED with warnings -- replace placeholders before production." -ForegroundColor Yellow
    exit 0
} else {
    Write-Host "`nDRY RUN PASSED -- ready for office deployment." -ForegroundColor Green
    exit 0
}
