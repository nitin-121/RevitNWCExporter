# ============================================================================
# Revit NWC Exporter — pyRevit / RevitPythonShell alternative
# ============================================================================
# Use this if C# add-in compilation isn't available on your office machine.
# Requires: pyRevit OR RevitPythonShell installed in Revit.
# Usage inside Revit: pyRevit -> Run Script -> select this file
# Or paste into RevitPythonShell.

import clr
clr.AddReference('RevitAPI')
clr.AddReference('RevitAPIUI')

from Autodesk.Revit.DB import *
from Autodesk.Revit.UI import *
from System.Collections.Generic import List

import os
import json
import sys
from datetime import datetime

# ---------------------------------------------------------------------------
# CONFIG — edit paths below or use config/export_config.json
# ---------------------------------------------------------------------------
CONFIG_PATH = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    '..', '..', 'config', 'export_config.json'
)

LOG_DIR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)),
    '..', '..', 'logs'
)


def log(msg, level='INFO'):
    """Write timestamped log entry."""
    os.makedirs(LOG_DIR, exist_ok=True)
    log_file = os.path.join(LOG_DIR, 'nwc_export.log')
    ts = datetime.now().strftime('%Y-%m-%d %H:%M:%S')
    with open(log_file, 'a') as f:
        f.write(f'[{ts}] [{level}] {msg}\n')
    print(f'[{level}] {msg}')


def load_config():
    """Load export configuration from JSON file."""
    if not os.path.exists(CONFIG_PATH):
        log(f'Config not found at {CONFIG_PATH}. Using defaults.', 'WARN')
        return {
            'export': {
                'output_directory': os.path.expandvars('%USERPROFILE%\\Desktop\\NWC_Exports'),
                'coordinates': 'Shared',
                'convert_element_properties': True,
                'divide_file_into_levels': False,
                'separate_files': False,
                'stop_on_error': False
            }
        }
    with open(CONFIG_PATH, 'r') as f:
        return json.load(f)


def get_active_document():
    """Get the active Revit document (works in pyRevit)."""
    try:
        doc = __revit__.ActiveUIDocument.Document
        return doc
    except:
        try:
            # Fallback for RevitPythonShell
            from rps import DocumentManager
            doc = DocumentManager.Instance.CurrentUIApplication.ActiveUIDocument.Document
            return doc
        except:
            log('No active Revit document found.', 'ERROR')
            return None


def export_to_nwc(doc, config):
    """Export all non-template 3D views to NWC format."""
    export_cfg = config.get('export', {})
    output_dir = export_cfg.get('output_directory', os.path.join(
        os.path.dirname(doc.PathName) if doc.PathName else os.path.expandvars('%USERPROFILE%\\Desktop'),
        'NWC_Exports'
    ))
    os.makedirs(output_dir, exist_ok=True)

    # Collect 3D views
    collector = FilteredElementCollector(doc).OfClass(View3D)
    views = list(collector.ToElements())
    views = [v for v in views if not v.IsTemplate]

    if not views:
        log('No 3D views found to export.', 'WARN')
        return 0, 0

    results = {'exported': 0, 'failed': 0, 'errors': []}

    for view in views:
        try:
            opts = NavisworksExportOptions()
            opts.ExportScope = NavisworksExportScope.View
            opts.ViewId = view.Id
            opts.Coordinates = export_cfg.get('coordinates', 'Shared')
            opts.ConvertElementProperties = export_cfg.get('convert_element_properties', True)
            opts.StopOnError = export_cfg.get('stop_on_error', False)

            safe_name = view.Name
            for c in '<>:"/\\|?*':
                safe_name = safe_name.replace(c, '_')

            file_path = os.path.join(output_dir, f'{safe_name}.nwc')
            log(f'Exporting: {view.Name} -> {file_path}')

            doc.Export(output_dir, f'{safe_name}.nwc', opts)
            results['exported'] += 1
            log(f'OK: {view.Name}')

        except Exception as ex:
            results['failed'] += 1
            results['errors'].append({'view': view.Name, 'error': str(ex)})
            log(f'FAIL: {view.Name}: {ex}', 'ERROR')

    # Summary
    log(f'Export complete: {results["exported"]} OK, {results["failed"]} FAIL')
    if results['errors']:
        error_log = os.path.join(output_dir, 'nwc_errors.log')
        with open(error_log, 'w') as f:
            for e in results['errors']:
                f.write(f'{e["view"]}: {e["error"]}\n')
        log(f'Errors written to: {error_log}')

    return results['exported'], results['failed']


# ---------------------------------------------------------------------------
# MAIN — runs when script is executed in Revit
# ---------------------------------------------------------------------------
if __name__ == '__main__':
    log('=== NWC Export started ===')

    config = load_config()
    doc = get_active_document()

    if doc:
        exported, failed = export_to_nwc(doc, config)
        log(f'=== NWC Export finished: {exported} exported, {failed} failed ===')
        if failed > 0:
            TaskDialog.Show('NWC Export', f'Exported: {exported}\nFailed: {failed}\nCheck logs.')
        else:
            TaskDialog.Show('NWC Export', f'Successfully exported {exported} views.')
    else:
        log('Export aborted: no document.', 'ERROR')
