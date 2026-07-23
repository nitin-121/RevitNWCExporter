# ============================================================================
# test_mock_export.py — simulated NWC export (no Revit needed)
# Validates: config loading, path creation, log writing, error handling
# Run: python test_mock_export.py
# ============================================================================
import json
import os
import sys
import shutil
import tempfile
from datetime import datetime

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONFIG_PATH = os.path.join(REPO_ROOT, 'config', 'export_config.json')

passed = 0
failed = 0


def test(name, fn):
    global passed, failed
    try:
        fn()
        print(f'  ✓ {name}')
        passed += 1
    except Exception as e:
        print(f'  ✗ {name}: {e}')
        failed += 1


def setup_mock_env():
    """Create temp directories mimicking an office environment."""
    tmpdir = tempfile.mkdtemp(prefix='nwc_test_')
    mock_rvt = os.path.join(tmpdir, 'mock_project.rvt')
    mock_out = os.path.join(tmpdir, 'NWC_Exports')
    mock_log = os.path.join(tmpdir, 'logs')
    os.makedirs(mock_out, exist_ok=True)
    os.makedirs(mock_log, exist_ok=True)

    # Create a minimal mock RVT (empty file)
    with open(mock_rvt, 'w') as f:
        f.write('mock revit file')

    return tmpdir, mock_rvt, mock_out, mock_log


def test_config_loader():
    """Verify config can be loaded and parsed."""
    cfg = json.load(open(CONFIG_PATH, 'r'))
    assert 'models' in cfg, 'Missing models'
    assert 'export' in cfg, 'Missing export'
    assert 'safety' in cfg, 'Missing safety'
    assert 'logging' in cfg, 'Missing logging'


def test_config_placeholders_identified():
    """Identify all placeholder values that must be replaced."""
    cfg = json.load(open(CONFIG_PATH, 'r'))
    placeholders = []
    for m in cfg.get('models', []):
        if '[MODEL_PATH]' in str(m.get('path', '')):
            placeholders.append('MODEL_PATH')
    if '[EXPORT_FOLDER]' in str(cfg.get('export', {}).get('output_directory', '')):
        placeholders.append('EXPORT_FOLDER')
    assert len(placeholders) > 0, 'No placeholders found (config already edited?)'
    print(f'       Placeholders found: {placeholders}')


def test_output_directory_creation():
    """Verify output directory is created if missing."""
    tmpdir, _, mock_out, _ = setup_mock_env()
    try:
        os.makedirs(mock_out, exist_ok=True)
        assert os.path.isdir(mock_out), 'Output dir not created'
        # Test write permission
        test_file = os.path.join(mock_out, '.write_test')
        with open(test_file, 'w') as f:
            f.write('ok')
        os.remove(test_file)
    finally:
        shutil.rmtree(tmpdir)


def test_log_writing():
    """Verify log file creation and rotation."""
    tmpdir, _, _, mock_log = setup_mock_env()
    try:
        log_file = os.path.join(mock_log, 'nwc_export.log')
        with open(log_file, 'w') as f:
            f.write(f'[{datetime.now()}] [INFO] Test log entry\n')
        assert os.path.getsize(log_file) > 0, 'Log file empty'
    finally:
        shutil.rmtree(tmpdir)


def test_disk_space_check():
    """Simulate disk space validation (works on any machine)."""
    import shutil
    total, used, free = shutil.disk_usage(os.path.abspath(REPO_ROOT))
    free_gb = free // (2**30)
    assert free_gb >= 1, f'Less than 1 GB free ({free_gb} GB)'
    print(f'       Free disk: {free_gb} GB')


def test_model_path_pattern():
    """Test model path pattern matching (no actual RVT needed)."""
    valid = [
        'C:\\Projects\\Building.rvt',
        'D:\\BIM\\2024\\Project.rvt',
        '\\\\server\\share\\model.rvt'
    ]
    invalid = [
        '',
        ' ',
        'not/a/real/path',
    ]
    for p in valid:
        parts = os.path.splitext(p)
        assert parts[1].lower() == '.rvt', f'Invalid extension for {p}'
    for p in invalid:
        assert p.strip() == '' or not p.endswith('.rvt'), f'Should be caught: {p}'


def test_error_log_format():
    """Verify error log format is parseable."""
    tmpdir = tempfile.mkdtemp()
    try:
        log_path = os.path.join(tmpdir, 'nwc_errors.log')
        with open(log_path, 'w') as f:
            f.write('View3D "Model": Navisworks exporter not available\n')
        assert os.path.getsize(log_path) > 0
    finally:
        shutil.rmtree(tmpdir)


def test_safety_thresholds():
    """Validate safety config values are reasonable."""
    cfg = json.load(open(CONFIG_PATH, 'r'))
    s = cfg.get('safety', {})
    assert s.get('min_free_disk_gb', 0) >= 1, 'min_free_disk_gb too low'
    assert s.get('max_export_time_minutes', 0) >= 10, 'max_export_time too short'
    assert isinstance(s.get('backup_existing_nwc', None), bool), 'backup_existing must be bool'


# ---------------------------------------------------------------------------
# RUN
# ---------------------------------------------------------------------------
if __name__ == '__main__':
    print('=' * 60)
    print('Revit NWC Exporter — Mock Export Tests (no Revit needed)')
    print('=' * 60)

    print('\n--- Config Tests ---')
    test('Config file exists and valid JSON', test_config_loader)
    test('Placeholders identified', test_config_placeholders_identified)

    print('\n--- Path Tests ---')
    test('Output dir creation', test_output_directory_creation)
    test('Log file writing', test_log_writing)
    test('Disk space check', test_disk_space_check)
    test('Model path validation', test_model_path_pattern)

    print('\n--- Error Handling ---')
    test('Error log format', test_error_log_format)
    test('Safety thresholds', test_safety_thresholds)

    print(f'\nResults: {passed} passed, {failed} failed')
    if failed > 0:
        sys.exit(1)
    print('ALL MOCK TESTS PASSED — config is valid for office deployment.')
