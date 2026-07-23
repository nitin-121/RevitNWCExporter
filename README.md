# Revit NWC Exporter v2

**Automated Navisworks (NWC) export from Autodesk Revit — designed for scheduled/nightly runs on office machines.**

[![GitHub](https://img.shields.io/badge/GitHub-nitin--121-RevitNWCExporter-blue)](https://github.com/nitin-121/RevitNWCExporter)

---

## Architecture

```
┌─────────────────────────────────────────────────────────────┐
│                    Office Machine                            │
│                                                             │
│  ┌──────────────┐    ┌──────────────────┐    ┌───────────┐  │
│  │ Task         │───▶│ run_export.ps1   │───▶│ Revit.exe │  │
│  │ Scheduler    │    │ (launcher)       │    │ (hidden)  │  │
│  │ (23:00)      │    │                  │    │           │  │
│  └──────────────┘    └──────────────────┘    └─────┬─────┘  │
│                                                     │        │
│                           ┌─────────────────────────┘        │
│                           ▼                                  │
│                    ┌──────────────┐    ┌──────────────┐      │
│                    │ App.cs       │───▶│ ExportCmd.cs │      │
│                    │ (env var     │    │ (loops 3D    │      │
│                    │  detected)   │    │  views,      │      │
│                    │ auto-runs    │    │  exports to  │      │
│                    │ on startup)  │    │  .nwc)       │      │
│                    └──────────────┘    └──────┬───────┘      │
│                                               │              │
│                                               ▼              │
│                    ┌──────────────────────────────────┐      │
│                    │  config/export_config.json        │      │
│                    │  → output dir, view filter, etc. │      │
│                    └──────────────────────────────────┘      │
│                                                             │
│  ┌──────────────────────────────────────────────────┐       │
│  │  Validation layer (run without Revit):            │       │
│  │  • test_dry_run.ps1 → checks config + paths      │       │
│  │  • validate_prerequisites.ps1 → checks Revit     │       │
│  │  • test_config.py / test_mock_export.py          │       │
│  └──────────────────────────────────────────────────┘       │
└─────────────────────────────────────────────────────────────┘
```

## What This Does

| Step | Component | Action |
|------|-----------|--------|
| 1 | `validate_prerequisites.ps1` | Checks Revit installed, NWC add-in present, paths exist, disk space OK |
| 2 | `run_export.ps1` | Loads config, sets `REVIT_NWC_AUTOEXPORT=1`, launches Revit minimized |
| 3 | `App.cs` (add-in) | Detects env var on startup, schedules export via Idling event |
| 4 | `ExportCommand.cs` | Collects all non-template 3D views, exports each to .nwc via API |
| 5 | Revit auto-exits | Journal command `ID_APP_EXIT` closes Revit after export |
| 6 | `logs/nwc_export_*.log` | Timestamped logs of every step |

## Prerequisites

| # | Item | Where to get | Required? |
|---|------|-------------|-----------|
| 1 | **Autodesk Revit** (2021+) | Autodesk | ✅ Yes |
| 2 | **Navisworks Exporter for Revit** | [Autodesk App Store](https://apps.autodesk.com/) (free) | ✅ **Required for NWC export** |
| 3 | .NET Framework 4.8 SDK | [dotnet.microsoft.com](https://dotnet.microsoft.com/download/dotnet-framework/net48) | Only if compiling C# add-in |
| 4 | PowerShell 5.1+ | Built into Windows 10/11 | ✅ Yes |

> ⚠️ **The Navisworks Exporter add-in is mandatory.** Without it, the Revit API throws `InvalidOperationException`. Install it on the office machine from the Autodesk App Store before running this tool.

## File Map

```
RevitNWCExporter/
│
├── config/                          # ← EDIT THESE FIRST
│   ├── export_config.json           #   Model paths, export settings
│   └── profiles/default.json        #   Export profile presets
│
├── src/
│   ├── CSharp/                      # C# Revit add-in (compiled)
│   │   ├── ExportCommand.cs         #   NWC export logic
│   │   ├── App.cs                   #   Revit entry + auto-export
│   │   ├── Config.cs                #   JSON loader + logger
│   │   ├── RevitNWCExporter.csproj  #   Build project
│   │   └── RevitNWCExporter.addin   #   Revit manifest
│   ├── Python/
│   │   └── nwc_export.py            # pyRevit alternative (no compile)
│   └── Tests/
│       ├── test_config.py           # Validates config without Revit
│       └── test_mock_export.py      # Simulated export pipeline
│
├── scripts/
│   ├── validate_prerequisites.ps1   # Pre-flight checks (run first)
│   ├── run_export.ps1               # Main launcher (for Task Scheduler)
│   ├── test_dry_run.ps1             # Dry-run validation (no Revit)
│   ├── setup_schedule.ps1           # Creates scheduled task
│   └── nwc_export_journal.txt       # Revit journal template (fallback)
│
├── deploy/
│   ├── install_addin.bat            # Install C# add-in into Revit
│   └── deploy_office.ps1            # Full office deployment wizard
│
├── logs/                            # Auto-created export logs
├── build.bat                        # Compile C# add-in
├── .env.example                     # Environment template
├── CHANGELOG.md
└── README.md
```

## Setup — Step by Step

### Step 1: Clone on office machine

```cmd
git clone https://github.com/nitin-121/RevitNWCExporter.git
cd RevitNWCExporter
```

### Step 2: Install Navisworks Exporter for Revit

Go to [Autodesk App Store](https://apps.autodesk.com/) → search **"Navisworks Exporter for Revit"** → Download & install on the office machine.

### Step 3: Edit config

Edit `config/export_config.json`:

```json
{
  "models": [
    {
      "path": "D:\\Projects\\Current_Building.rvt",
      "name": "Current_Building",
      "enabled": true,
      "views": ["{3D}", "Structure"]
    }
  ],
  "export": {
    "output_directory": "D:\\Exports\\NWC",
    "coordinates": "Shared",
    "convert_element_properties": true
  },
  "safety": {
    "min_free_disk_gb": 10,
    "max_export_time_minutes": 60,
    "backup_existing_nwc": true
  }
}
```

Replace `[MODEL_PATH]` and `[EXPORT_FOLDER]` with your actual paths.

### Step 4: Run dry-run validation (safe, no Revit needed)

```powershell
.\scripts\test_dry_run.ps1
```

This checks:
- Config file is valid JSON
- All required files exist
- Placeholders are identified
- Log directory is writable

### Step 5: Check prerequisites

```powershell
.\scripts\validate_prerequisites.ps1 -RevitVersion 2024
```

Change `2024` to your installed Revit version.

### Step 6: Build C# add-in

```cmd
build.bat 2024
```

Or install [Python alternative](#python-alternative-pyrevit) without building.

### Step 7: Install add-in into Revit

```cmd
deploy\install_addin.bat 2024
```

### Step 8: Schedule nightly export

```powershell
.\scripts\setup_schedule.ps1 -RevitFile "D:\Projects\Building.rvt" -RevitVersion 2024 -Time "23:00"
```

To view scheduled tasks: Open **Task Scheduler** → Task Scheduler Library → "Revit NWC Export".

### Step 9: Test one-shot export

```powershell
.\scripts\run_export.ps1 -RevitFile "D:\Projects\Building.rvt" -RevitVersion 2024
```

## Python Alternative (pyRevit)

If you can't compile the C# add-in, use the Python version:

1. Install [pyRevit](https://github.com/eirannejad/pyRevit/releases) in Revit
2. In Revit, go to pyRevit tab → **Run Script** → select `src\Python\nwc_export.py`
3. Script reads `config/export_config.json` and exports all 3D views

## Dry Run / Test Strategy

All tests work **without Revit installed** — run them on any machine:

| Test | What it validates | Run command |
|------|------------------|-------------|
| Config validation | JSON schema, required fields, types | `python src\Tests\test_config.py` |
| Mock export | Path creation, log writing, disk check, error handling | `python src\Tests\test_mock_export.py` |
| Dry-run script | Full pipeline check (no Revit) | `.\scripts\test_dry_run.ps1` |
| Prerequisite check | Revit, NWC add-in, permissions, disk space | `.\scripts\validate_prerequisites.ps1` |

## Error Handling & Safety

| Scenario | What happens |
|----------|-------------|
| Revit not found | Script exits with error, logged |
| Navisworks add-in missing | Validation script warns; export will throw API error |
| Disk space < 10 GB | Export aborts before launching Revit |
| Export takes > 60 min | Process is killed; timeout logged |
| Model file missing | Skipped with warning; other models still processed |
| NWC file already exists | Backed up with timestamp suffix (if `backup_existing_nwc: true`) |
| Revit crashes | `WaitForExit` returns; error code logged |

## Troubleshooting

| Symptom | Likely Cause | Fix |
|---------|-------------|-----|
| `NavisworksExportOptions` throws | Navisworks Exporter not installed | Install from Autodesk App Store |
| Revit window appears (not minimized) | Script launched interactively | Run via Task Scheduler (background) |
| No NWC files created | ViewNames filter doesn't match | Remove `"views"` or add view names that exist |
| Revit doesn't close after export | License agreement dialog | Ensure Revit is licensed (not trial) |
| Task Scheduler task runs but no export | User not logged in → no Revit license | Check "Run whether user is logged on or not" + "Run with highest privileges" |
| `ID_APP_EXIT` journal error | Revit version differences | Minor — Revit stays open, log the export completed |
| Config placeholder [MODEL_PATH] | Not edited yet | Edit `config/export_config.json` |

## Security Notes

- **No admin rights needed** for the Revit add-in (installs to `%APPDATA%`)
- **Task Scheduler** runs as current user (no SYSTEM elevation)
- **No network calls** — all processing is local
- **Logs** contain file paths only (no model data exported to logs)
- **.env** is gitignored — never commit credentials or paths

## What To Change Before Running

| File | Field | Your Value |
|------|-------|-----------|
| `config/export_config.json` | `models[0].path` | Path to your .rvt file |
| `config/export_config.json` | `export.output_directory` | Where NWC files should go |
| `config/profiles/default.json` | `export.output_directory` | Same or different path |
| `build.bat` | Run with your Revit version | `build.bat 2024` → `build.bat 2025` |
| `.env.example` (→ `.env`) | `REVIT_VERSION` | Your Revit year |
| `.env.example` (→ `.env`) | `MODEL_PATH` | Full path to .rvt |
| `.env.example` (→ `.env`) | `EXPORT_FOLDER` | Output folder |
| `.env.example` (→ `.env`) | `TASK_SCHEDULE` | Desired run time |

## Compatibility

| Revit | C# Add-in | Python (pyRevit) |
|-------|-----------|-----------------|
| 2021 | ✅ | ✅ |
| 2022 | ✅ | ✅ |
| 2023 | ✅ | ✅ |
| 2024 | ✅ (default) | ✅ |
| 2025 | ✅ | ✅ |
| 2026 | ✅ | ✅ |

## License

MIT — use freely in your office. No warranty, but we try hard.
