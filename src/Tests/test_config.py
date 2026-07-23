# ============================================================================
# test_config.py — validate export_config.json WITHOUT Revit
# Run: python test_config.py
# Works on ANY machine (no Revit needed)
# ============================================================================
import json
import os
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
CONFIG_PATH = os.path.join(REPO_ROOT, 'config', 'export_config.json')
PROFILES_DIR = os.path.join(REPO_ROOT, 'config', 'profiles')

errors = 0
warnings = 0


def check(condition, msg, level='ERROR'):
    global errors, warnings
    if not condition:
        if level == 'ERROR':
            errors += 1
            print(f'  ✗ {msg}')
        else:
            warnings += 1
            print(f'  ⚠ {msg}')
    else:
        print(f'  ✓ {msg}')


def test_config_schema():
    """Validate export_config.json structure and types."""
    global warnings
    print('\n1. Config structure')
    with open(CONFIG_PATH, 'r') as f:
        cfg = json.load(f)

    check('models' in cfg, 'Has "models" array')
    check('export' in cfg, 'Has "export" object')
    check('logging' in cfg, 'Has "logging" object')
    check('safety' in cfg, 'Has "safety" object')

    if 'models' in cfg:
        check(isinstance(cfg['models'], list), '"models" is an array')
        check(len(cfg['models']) > 0, 'At least one model defined')
        for i, m in enumerate(cfg['models']):
            check('path' in m, f'model[{i}] has "path"')
            check('enabled' in m, f'model[{i}] has "enabled"')
            if m.get('path') == '[MODEL_PATH]':
                warnings += 1
                print(f'  ⚠ model[{i}].path = placeholder [MODEL_PATH] — edit before running')

    if 'export' in cfg:
        e = cfg['export']
        check('output_directory' in e, 'Has output_directory')
        if e.get('output_directory') == '[EXPORT_FOLDER]':
            warnings += 1
            print('  ⚠ output_directory = placeholder [EXPORT_FOLDER] — edit before running')
        check(isinstance(e.get('convert_element_properties', True), bool),
              'convert_element_properties is boolean')

    if 'safety' in cfg:
        s = cfg['safety']
        check('min_free_disk_gb' in s, 'Has min_free_disk_gb')
        check('max_export_time_minutes' in s, 'Has max_export_time_minutes')

    return cfg


def test_profile_schema():
    """Validate all profiles in config/profiles/."""
    print('\n2. Profile schemas')
    if not os.path.isdir(PROFILES_DIR):
        print('  ⚠ No profiles directory')
        return

    profiles = [f for f in os.listdir(PROFILES_DIR) if f.endswith('.json')]
    check(len(profiles) > 0, f'Found {len(profiles)} profile(s)')

    for pf in profiles:
        path = os.path.join(PROFILES_DIR, pf)
        with open(path, 'r') as f:
            data = json.load(f)
        check('export' in data, f'{pf}: has export config')
        check('scheduling' in data, f'{pf}: has scheduling config')


def test_paths_accessible():
    """Check if referenced paths exist (soft check — may fail on this machine)."""
    print('\n3. Path accessibility (may fail on non-office machine — OK)')
    cfg = json.load(open(CONFIG_PATH, 'r'))

    for m in cfg.get('models', []):
        p = m.get('path', '')
        if p and p != '[MODEL_PATH]':
            exists = os.path.exists(p)
            if exists:
                check(exists, f'{p} exists')
                check(os.access(os.path.dirname(p) if os.path.isfile(p) else p, os.R_OK),
                      f'{p} is readable')
            else:
                print(f'  ~ {p} not found (expected on non-office machine)')

    out_dir = cfg.get('export', {}).get('output_directory', '')
    if out_dir and out_dir != '[EXPORT_FOLDER]':
        check(os.path.exists(out_dir) or os.access(os.path.dirname(out_dir), os.W_OK) if os.path.dirname(out_dir) else False,
              f'Output dir writable', 'WARN')
    else:
        print('  ~ Output dir not validated (placeholder or empty)')


def test_logging_config():
    """Validate logging configuration."""
    print('\n4. Logging configuration')
    cfg = json.load(open(CONFIG_PATH, 'r'))
    log_cfg = cfg.get('logging', {})
    check('level' in log_cfg, 'Log level defined')
    valid_levels = ['DEBUG', 'INFO', 'WARN', 'ERROR']
    check(log_cfg.get('level', '') in valid_levels,
          f'Log level is valid ({valid_levels})')
    check(isinstance(log_cfg.get('max_log_age_days', 30), int),
          'max_log_age_days is integer')
    logs_dir = os.path.join(REPO_ROOT, 'logs')
    check(os.path.isdir(logs_dir), 'logs/ directory exists', 'WARN')


def test_safety_config():
    """Validate safety thresholds."""
    print('\n5. Safety configuration')
    cfg = json.load(open(CONFIG_PATH, 'r'))
    s = cfg.get('safety', {})
    check(s.get('min_free_disk_gb', 0) >= 1, 'min_free_disk_gb >= 1 GB')
    check(s.get('max_export_time_minutes', 0) >= 10, 'max_export_time_minutes >= 10')
    check(isinstance(s.get('backup_existing_nwc', True), bool), 'backup_existing is boolean')


def test_env_example():
    """Check .env.example has all expected placeholders."""
    print('\n6. Environment template')
    env_path = os.path.join(REPO_ROOT, '.env.example')
    check(os.path.exists(env_path), '.env.example exists')

    with open(env_path, 'r') as f:
        content = f.read()

    placeholders = [
        '[REVIT_VERSION]',
        '[MODEL_PATH]',
        '[EXPORT_FOLDER]',
        '[TASK_SCHEDULE]'
    ]
    for ph in placeholders:
        check(ph in content, f'Contains {ph}')


# ---------------------------------------------------------------------------
# RUN
# ---------------------------------------------------------------------------
if __name__ == '__main__':
    print('=' * 60)
    print('Revit NWC Exporter — Config Validation (no Revit needed)')
    print('=' * 60)

    test_config_schema()
    test_profile_schema()
    test_paths_accessible()
    test_logging_config()
    test_safety_config()
    test_env_example()

    print('\n' + '=' * 60)
    if errors:
        print(f'FAILED: {errors} error(s), {warnings} warning(s)')
        sys.exit(1)
    elif warnings:
        print(f'PASSED with {warnings} warning(s)')
        sys.exit(0)
    else:
        print('ALL TESTS PASSED')
        sys.exit(0)
