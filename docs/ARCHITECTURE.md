# Architecture — Revit NWC Exporter

## Design Decisions

### 1. C# Revit Add-in (primary) + Python/pyRevit (fallback)
- C# add-in is the **primary** approach — full API access, runs in-process, no external deps
- Python script is the **fallback** — works with pyRevit, no compilation needed
- Both share the same JSON config file

### 2. Environment Variable Trigger
- `REVIT_NWC_AUTOEXPORT=1` → `App.cs` detects on startup → schedules export via Idling event → exports → exits
- Cleaner than journal files, more reliable than command-line args

### 3. Config-Driven
- Single `export_config.json` controls all behavior
- Multi-model support (array of {path, name, enabled, views})
- JSON Schema validation via test_config.py

### 4. Safety-First
- Pre-flight checks before launching Revit (disk space, paths, permissions)
- Timeout kills Revit if export hangs (>60 min)
- Backup existing NWC files before overwrite
- Structured logging to `logs/` directory

### 5. Dry-Run / Test without Revit
- `test_config.py` validates JSON schema + values
- `test_mock_export.py` simulates path creation, log writing, error handling
- `test_dry_run.ps1` checks project structure, scripts, config
- `validate_prerequisites.ps1` checks office machine readiness

## Data Flow

```
┌─────────────────────────────────────────────────────┐
│                    SCHEDULED FLOW                     │
│                                                       │
│  Task Scheduler                                       │
│    │                                                  │
│    ▼                                                  │
│  run_export.ps1                                       │
│    ├── Load config/export_config.json                  │
│    ├── Validate prerequisites                          │
│    ├── Check disk space (≥10GB)                       │
│    ├── Set REVIT_NWC_AUTOEXPORT=1                     │
│    ├── Launch Revit.exe [model.rvt] (minimized)       │
│    │                                                  │
│    ▼ (inside Revit)                                   │
│  App.OnStartup()                                      │
│    ├── Create ribbon button ("NWC Export")            │
│    ├── Detect env var REVIT_NWC_AUTOEXPORT            │
│    ├── Subscribe to Idling event                      │
│    │                                                  │
│    ▼ (on Idling, doc loaded)                          │
│  ExportCommand.Execute()                              │
│    ├── Load config                                    │
│    ├── Collect non-template 3D views                  │
│    ├── For each view:                                 │
│    │   ├── Create NavisworksExportOptions             │
│    │   ├── doc.Export(outputDir, name.nwc, opts)      │
│    │   ├── Log success/failure                        │
│    │   └── Write errors to nwc_errors.log             │
│    ├── Show summary TaskDialog                        │
│    └── Return Result                                  │
│    │                                                  │
│    ▼                                                  │
│  App.OnAutoExport()                                   │
│    ├── Unsubscribe Idling                             │
│    ├── Journal.CommandId = "ID_APP_EXIT"              │
│    └── Revit closes                                   │
│    │                                                  │
│    ▼ (back in PowerShell)                             │
│  run_export.ps1 (resumes after WaitForExit)            │
│    ├── Check NWC files in output dir                  │
│    ├── Write summary log                              │
│    └── Exit with status code                          │
└─────────────────────────────────────────────────────┘
```

## Error Handling

| Layer | Error | Action |
|-------|-------|--------|
| validate_prerequisites | Revit missing | Exit code 1, clear message |
| validate_prerequisites | NWC add-in missing | Warning, but continue (export will fail in Revit) |
| run_export.ps1 | Config parse error | Exit code 1, log syntax error details |
| run_export.ps1 | Disk space < min | Exit code 5, abort before launching Revit |
| run_export.ps1 | Revit launch fails | Exit code 8, log exception |
| run_export.ps1 | Revit timeout | Kill process (Exit 7), log warning |
| ExportCommand.cs | View export fails | Log error, continue with next view |
| ExportCommand.cs | Fatal exception | Show TaskDialog, return Failed |

## Future Expansion (Headroom)

- **Multi-file support**: Already supported (`models[]` array)
- **Multiple profiles**: `config/profiles/` directory ready
- **Different schedules**: `setup_schedule.ps1` supports daily/weekly/custom
- **Email notification**: Add `Send-MailMessage` in run_export.ps1 after completion
- **Network output**: Output directory can be UNC path (ensure Revit has network permissions)
- **Revit Server / BIM 360**: Modify model path to cloud path if needed
- **Batch processing**: models array processes sequentially; can parallelize with multiple Revit instances
