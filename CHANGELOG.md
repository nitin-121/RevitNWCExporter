# Changelog

## 2.0.0 (2026-07-24)
- **Complete redesign** for production office deployment
- Added: `validate_prerequisites.ps1` — pre-flight environment checks
- Added: `test_dry_run.ps1` — full pipeline validation without Revit
- Added: Python/pyRevit alternative (`src/Python/nwc_export.py`)
- Added: Config-driven multi-model support (`config/export_config.json`)
- Added: Safety thresholds (disk space, timeouts, backup)
- Added: Structured logging to `logs/` directory
- Added: Placeholder system ([MODEL_PATH], [EXPORT_FOLDER], etc.)
- Added: `deploy_office.ps1` deployment wizard
- Added: Test suite (`test_config.py`, `test_mock_export.py`)
- Added: Architecture docs (`docs/ARCHITECTURE.md`)
- Improved: Auto-export via `REVIT_NWC_AUTOEXPORT` environment variable
- Improved: Error handling with per-view continue-on-fail
- Improved: C# add-in with ribbon panel and auto-exit

## 1.0.0 (2026-07-24)
- Initial release: basic Revit add-in with NWC export
- PowerShell launcher for scheduled execution
- GitHub-ready project structure
