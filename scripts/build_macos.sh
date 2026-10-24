#!/usr/bin/env bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )"
cd "$DIR"

echo "============================================="
echo "   Building Standalone macOS App: SQLeazy    "
echo "============================================="

# 1. Ensure assets/SQLeazy.icns exists
if [ ! -f "assets/SQLeazy.icns" ]; then
    echo "❌ Error: assets/SQLeazy.icns not found!"
    exit 1
fi
echo "✓ macOS icon: assets/SQLeazy.icns ready"

# Compile native macOS helper library
if [ -f "sqleazy/ui/macos_helper.m" ]; then
    echo "⚙ Compiling native Cocoa helper (macos_helper.dylib)..."
    clang -shared -fPIC -framework Cocoa -o sqleazy/ui/macos_helper.dylib sqleazy/ui/macos_helper.m
    echo "✓ Cocoa helper compiled: sqleazy/ui/macos_helper.dylib"
fi

# 2. Check virtual environment or system Python for pyinstaller
PY_BIN=".venv/bin/python"
if [ ! -f "$PY_BIN" ]; then
    PY_BIN="python3"
fi

PYINSTALLER=".venv/bin/pyinstaller"
if [ ! -f "$PYINSTALLER" ]; then
    if ! command -v pyinstaller &> /dev/null; then
        echo "⚙ Installing PyInstaller into environment..."
        .venv/bin/pip install pyinstaller
    fi
    PYINSTALLER="pyinstaller"
fi
echo "✓ PyInstaller: $("$PYINSTALLER" --version)"

# 3. Clean previous build artifacts
echo "🧹 Cleaning previous build..."
rm -rf build dist/SQLeazy.app dist/SQLeazy

# 4. Build .app bundle
echo "🚀 Building SQLeazy.app with PyInstaller..."
"$PYINSTALLER" --clean -y SQLeazy.spec

echo ""
echo "============================================="
echo "✓ Success! Application built at:"
echo "   $DIR/dist/SQLeazy.app"
echo "============================================="

# 5. DMG packaging
if [ "$1" != "--no-dmg" ]; then
    echo "📦 Packaging into dist/SQLeazy.dmg with Applications shortcut..."
    rm -f dist/SQLeazy.dmg
    DMG_STAGING="build/dmg_staging"
    rm -rf "$DMG_STAGING"
    mkdir -p "$DMG_STAGING"
    cp -R "dist/SQLeazy.app" "$DMG_STAGING/"
    ln -s /Applications "$DMG_STAGING/Applications"
    if [ -f "assets/SQLeazy.icns" ]; then
        cp "assets/SQLeazy.icns" "$DMG_STAGING/.VolumeIcon.icns"
        SetFile -c icnC "$DMG_STAGING/.VolumeIcon.icns" 2>/dev/null || true
        SetFile -a C "$DMG_STAGING" 2>/dev/null || true
    fi
    hdiutil create -volname "SQLeazy" -srcfolder "$DMG_STAGING" -ov -format UDZO "dist/SQLeazy.dmg"
    rm -rf "$DMG_STAGING"
    DMG_SIZE=$(du -h dist/SQLeazy.dmg | cut -f1)
    echo "✓ DMG created: $DIR/dist/SQLeazy.dmg ($DMG_SIZE)"

    if [ -d "downloads" ] && [ "$(cd downloads && pwd -P)" != "$(cd dist && pwd -P)" ]; then
        echo "📂 Synchronizing to downloads/ folder..."
        cp -f "dist/SQLeazy.dmg" "downloads/SQLeazy.dmg"
        rm -rf "downloads/SQLeazy.app"
        cp -R "dist/SQLeazy.app" "downloads/SQLeazy.app"
        echo "✓ Synchronized to downloads/SQLeazy.dmg and downloads/SQLeazy.app"
    fi
fi

