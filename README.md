# Revit NWC Exporter

Automated Navisworks (NWC) export from Revit — for scheduled/nightly runs via Windows Task Scheduler or one-click within Revit.

## Prerequisites

| Item | Required | Notes |
|------|----------|-------|
| **Navisworks Exporter for Revit** | ✅ YES | Free add-in from [Autodesk App Store](https://apps.autodesk.com/) — enables NWC export in Revit API |
| **Revit** (2021+) | ✅ YES | Tested on 2024-2026 |
| **.NET Framework 4.8 SDK** | To build | Or Visual Studio 2022+ |

> ⚠️ The Navisworks Exporter add-in is **required**. Without it, Revit cannot export NWC. Download from Autodesk App Store and install on your office machine.

## Quick Start

### 1. Build

```cmd
build.bat 2024
```
Replace `2024` with your Revit version. Output goes to `dist\`.

### 2. Install in Revit

```cmd
scripts\install_addin.bat 2024
```
Copies the DLL + manifest to `%APPDATA%\Autodesk\Revit\Addins\2024\`.  
Start Revit → look for **"NWC"** ribbon panel → **"Export NWC"** button.

### 3. Configure

Edit `config\export_config.json`:

```json
{
  "OutputDirectory": "D:\\Exports\\NWC",
  "ViewNames": ["{3D}", "Model"],
  "Coordinates": "Shared",
  "ConvertElementProperties": true,
  "DivideFileIntoLevels": false,
  "SeparateFiles": false,
  "Parameter": "Comments"
}
```

- `OutputDirectory` — where NWC files go (blank = `NWC_Exports\` beside the RVT)
- `ViewNames` — if empty, exports ALL 3D views; if specified, only those named
- Config is read from: RVT folder → Addins folder → AppData

### 4. Interactive Use

In Revit, click **"NWC" → "Export NWC"**. A dialog shows results.

### 5. Scheduled (Headless) Export

Run once:
```powershell
.\scripts\run_export.ps1 -RevitFile "D:\Projects\Building.rvt" -RevitVersion 2024
```

Schedule nightly:
```powershell
.\scripts\setup_schedule.ps1 -RevitFile "D:\Projects\Building.rvt" -Time "23:00"
```

The script sets `REVIT_NWC_AUTOEXPORT=1` → launches Revit → add-in exports on startup → Revit closes automatically.

## How It Works

```
┌──────────────┐     ┌──────────────────┐     ┌──────────────┐
│ Task         │────▶│ run_export.ps1   │────▶│ Revit.exe    │
│ Scheduler    │     │ sets env var     │     │ (minimized)  │
└──────────────┘     └──────────────────┘     └──────┬───────┘
                                                     │
                                              ┌──────▼───────┐
                                              │ Add-in reads  │
                                              │ config, loops │
                                              │ over 3D views │
                                              │ exports to    │
                                              │ NWC, exits    │
                                              └──────────────┘
```

## Project Structure

```
RevitNWCExporter/
├── src/                    # C# source
│   ├── ExportCommand.cs    # NWC export logic
│   ├── App.cs              # Revit add-in entry + auto-export
│   ├── Config.cs           # JSON config loader
│   └── RevitNWCExporter.csproj
├── scripts/
│   ├── RevitNWCExporter.addin  # Revit manifest
│   ├── install_addin.bat       # Install to Revit
│   ├── run_export.ps1          # Headless launcher
│   └── setup_schedule.ps1      # Task Scheduler setup
├── config/
│   └── export_config.json      # Export configuration
├── build.bat                   # Compile
├── .gitignore
├── LICENSE
└── README.md
```

## Task Scheduler Setup (Manual)

If the automated script doesn't work in your environment:

1. Open **Task Scheduler**
2. Create Task → **Trigger**: Daily at desired time
3. **Action**: Start `PowerShell.exe`
4. **Arguments**:
```
-NoProfile -ExecutionPolicy Bypass -File "C:\RevitNWCExporter\scripts\run_export.ps1" -RevitFile "D:\Building.rvt" -RevitVersion 2024
```

## Troubleshooting

| Symptom | Cause | Fix |
|---------|-------|-----|
| "This operation requires an active Navisworks exporter add-in" | Navisworks Exporter not installed | Install from Autodesk App Store |
| No 3D views exported | ViewNames filter mismatch | Remove `ViewNames` or add correct names |
| Revit doesn't close after export | License dialog | Ensure Revit is licensed (not trial) |
| Task doesn't run at night | User not logged in | Check "Run whether user is logged on or not" |

## License

MIT
