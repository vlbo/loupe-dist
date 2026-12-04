# -*- mode: python ; coding: utf-8 -*-
import os
import sys

# Ensure repository root is on sys.path so collect_submodules can discover sqleazy submodules
spec_root = os.path.abspath(SPECPATH if 'SPECPATH' in globals() else os.getcwd())
if spec_root not in sys.path:
    sys.path.insert(0, spec_root)

from PyInstaller.utils.hooks import collect_submodules, collect_data_files

block_cipher = None

added_files = [
    ('assets', 'assets'),
    ('sqleazy/ab_wiki', 'sqleazy/ab_wiki'),
] + ([('ab_wiki', 'ab_wiki')] if os.path.exists('ab_wiki') else []) + collect_data_files('duckdb')

added_binaries = [
    ('sqleazy/ui/macos_helper.dylib', 'sqleazy/ui'),
] if os.path.exists('sqleazy/ui/macos_helper.dylib') else []

hidden_imports = [
    'PyQt5',
    'PyQt5.QtCore',
    'PyQt5.QtGui',
    'PyQt5.QtWidgets',
    'PyQt5.sip',
    'pandas',
    'numpy',
    'scipy',
    'scipy.stats',
    'openpyxl',
    'duckdb',
    'sqlite3',
    'psycopg2',
    'pymysql',
    'trino',
    'pyarrow',
    'pyarrow.parquet',
] + collect_submodules('sqleazy') + collect_submodules('clickhouse_connect') + collect_submodules('pyqtgraph') + collect_submodules('sqlparse') + collect_submodules('duckdb') + collect_submodules('pyarrow')

a = Analysis(
    ['main.py'],
    pathex=['.'],
    binaries=added_binaries,
    datas=added_files,
    hiddenimports=hidden_imports,
    hookspath=[],
    hooksconfig={},
    runtime_hooks=[],
    excludes=['tkinter', 'matplotlib', 'IPython', 'jupyter'],
    win_no_prefer_redirects=False,
    win_private_assemblies=False,
    cipher=block_cipher,
    noarchive=False,
)

pyz = PYZ(a.pure, a.zipped_data, cipher=block_cipher)

exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name='SQLeazy',
    debug=False,
    bootloader_ignore_signals=False,
    strip=False,
    upx=True,
    console=False,
    disable_windowed_traceback=False,
    argv_emulation=False,
    target_arch=None,
    codesign_identity=None,
    entitlements_file=None,
)

coll = COLLECT(
    exe,
    a.binaries,
    a.zipfiles,
    a.datas,
    strip=False,
    upx=True,
    upx_exclude=[],
    name='SQLeazy',
)

# Read the app version from the core package so the bundle metadata
# always matches the released __version__ (spec runs from the core dir).
import re as _re
try:
    with open('sqleazy/__init__.py') as _f:
        _app_version = _re.search(r'__version__ = "([^"]+)"', _f.read()).group(1)
except Exception:
    _app_version = '0.0.0'

app = BUNDLE(
    coll,
    name='SQLeazy.app',
    icon='assets/SQLeazy.icns',
    bundle_identifier='com.sqleazy.app',
    info_plist={
        'CFBundleName': 'SQLeazy',
        'CFBundleDisplayName': 'SQLeazy',
        'CFBundleGetInfoString': 'ClickHouse IDE & Analytics Lab',
        'CFBundleIdentifier': 'com.sqleazy.app',
        'CFBundleVersion': _app_version,
        'CFBundleShortVersionString': _app_version,
        'NSHumanReadableCopyright': 'Copyright © 2026 SQLeazy',
        'NSHighResolutionCapable': True,
        'NSRequiresAquaSystemAppearance': False,
        'LSApplicationCategoryType': 'public.app-category.developer-tools',
    },
)
