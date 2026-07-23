# Revit NWC Exporter — Obsidian Vault Note

Created: 2026-07-24
Tags: #revit #nwc #automation #bim #office

## Repo
[github.com/nitin-121/RevitNWCExporter](https://github.com/nitin-121/RevitNWCExporter)

## Purpose
Automated Navisworks (NWC) export from Revit for scheduled/nightly runs on office machine.

## Architecture
```
Task Scheduler (23:00) → run_export.ps1 → Revit.exe (minimized)
    → App.cs detects REVIT_NWC_AUTOEXPORT=1 → ExportCommand.cs
    → loops 3D views, exports to NWC → Revit auto-exits → log written
```

## Files

### C# Add-in (main approach)
| File | Role |
|------|------|
| `ExportCommand.cs` | Collects 3D views, exports each to .nwc via `NavisworksExportOptions` |
| `App.cs` | Revit entry point, ribbon button, auto-export on env var |
| `Config.cs` | JSON config loader + file logger |

### PowerShell Scripts (automation layer)
| Script | Role |
|--------|------|
| `validate_prerequisites.ps1` | Check Revit, NWC add-in, paths, disk |
| `run_export.ps1` | Main launcher: validate → set env var → launch Revit → wait |
| `test_dry_run.ps1` | Full pipeline check without Revit |
| `setup_schedule.ps1` | Create Windows Task Scheduler task |

### Tests (work without Revit)
| Test | What it checks |
|------|---------------|
| `test_config.py` | JSON schema, required fields, placeholders |
| `test_mock_export.py` | Path creation, log writing, disk space, error format |

## Prerequisites (Office Machine)
1. Revit 2021+ installed
2. **Navisworks Exporter for Revit** (free, Autodesk App Store) — **MANDATORY**
3. PowerShell 5.1+
4. .NET SDK (only for compiling C# add-in)

## Deploy
```powershell
build.bat 2024
deploy\install_addin.bat 2024
.\scripts\setup_schedule.ps1 -RevitFile "D:\Building.rvt" -Time "23:00"
```

## Key Safety
- `min_free_disk_gb: 10` — abort if less than 10GB free
- `max_export_time_minutes: 60` — kill Revit if export exceeds 1 hour
- `backup_existing_nwc: true` — timestamp backup before overwrite
- Validation runs before every export
- Dry-run mode tests everything without launching Revit

## Placeholders to Replace
- `[MODEL_PATH]` → actual .rvt path
- `[EXPORT_FOLDER]` → output directory
- `[REVIT_VERSION]` → e.g., 2024
- `[TASK_SCHEDULE]` → e.g., 23:00
