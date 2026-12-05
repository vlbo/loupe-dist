#!/usr/bin/env bash
set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
DIST_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"

# 1. Resolve CORE_DIR (loupe source code)
if [ -n "$1" ] && [ -f "$1/main.py" ]; then
    CORE_DIR="$( cd "$1" && pwd )"
elif [ -f "main.py" ]; then
    CORE_DIR="$( pwd )"
elif [ -f "$DIST_DIR/../loupe/main.py" ]; then
    CORE_DIR="$( cd "$DIST_DIR/../loupe" && pwd )"
elif [ -f "$DIST_DIR/loupe-core/main.py" ]; then
    CORE_DIR="$( cd "$DIST_DIR/loupe-core" && pwd )"
else
    echo "❌ Error: Could not locate loupe core repository (main.py)."
    exit 1
fi

echo "============================================="
echo "   Building Standalone macOS App: Loupe    "
echo "============================================="
echo "✓ Distribution Repo: $DIST_DIR"
echo "✓ Core Code Repo:     $CORE_DIR"

# 2. Ensure assets/Loupe.icns exists
if [ ! -f "$DIST_DIR/assets/Loupe.icns" ]; then
    echo "❌ Error: $DIST_DIR/assets/Loupe.icns not found!"
    exit 1
fi

# Sync packaging assets and spec to CORE_DIR for PyInstaller
cp -R "$DIST_DIR/assets" "$CORE_DIR/"
cp "$DIST_DIR/Loupe.spec" "$CORE_DIR/"

cd "$CORE_DIR"
export PYTHONPATH="$CORE_DIR:$PYTHONPATH"

# 3. Compile native macOS Cocoa helper library
if [ -f "loupe/ui/macos_helper.m" ]; then
    echo "⚙ Compiling native Cocoa helper (macos_helper.dylib)..."
    clang -shared -fPIC -framework Cocoa -o loupe/ui/macos_helper.dylib loupe/ui/macos_helper.m
    echo "✓ Cocoa helper compiled: loupe/ui/macos_helper.dylib"
fi

# 4. Check virtual environment or system Python for pyinstaller
PYINSTALLER=""
if [ -f "$CORE_DIR/.venv/bin/pyinstaller" ]; then
    PYINSTALLER="$CORE_DIR/.venv/bin/pyinstaller"
elif [ -f "$DIST_DIR/.venv/bin/pyinstaller" ]; then
    PYINSTALLER="$DIST_DIR/.venv/bin/pyinstaller"
elif command -v pyinstaller &> /dev/null; then
    PYINSTALLER="pyinstaller"
else
    echo "⚙ Installing PyInstaller into environment..."
    if [ -f "$CORE_DIR/.venv/bin/pip" ]; then
        "$CORE_DIR/.venv/bin/pip" install pyinstaller
        PYINSTALLER="$CORE_DIR/.venv/bin/pyinstaller"
    else
        pip install pyinstaller
        PYINSTALLER="pyinstaller"
    fi
fi
echo "✓ Using PyInstaller: $("$PYINSTALLER" --version)"

# 5. Clean previous build artifacts
echo "🧹 Cleaning previous build..."
rm -rf build dist/Loupe.app dist/Loupe dist/Loupe.dmg dist/Loupe-macOS.zip dist/checksums.txt

# 6. Build .app bundle
echo "🚀 Building Loupe.app with PyInstaller..."
"$PYINSTALLER" --clean -y Loupe.spec

echo ""
echo "============================================="
echo "✓ Success! Application bundle built at:"
echo "   $CORE_DIR/dist/Loupe.app"
echo "============================================="

# 7. Create ZIP archive for in-app auto updates
echo "📦 Creating ZIP archive for in-app updates (Loupe-macOS.zip)..."
(
    cd "$CORE_DIR/dist"
    zip -r -y -q Loupe-macOS.zip Loupe.app
)
ZIP_SIZE=$(du -h "$CORE_DIR/dist/Loupe-macOS.zip" | cut -f1)
echo "✓ ZIP created: $CORE_DIR/dist/Loupe-macOS.zip ($ZIP_SIZE)"

# 8. Create DMG packaging
echo "📦 Packaging into dist/Loupe.dmg with Applications shortcut..."
DMG_STAGING="$CORE_DIR/build/dmg_staging"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"
cp -R "$CORE_DIR/dist/Loupe.app" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"

if [ -f "$DIST_DIR/assets/Loupe.icns" ]; then
    cp "$DIST_DIR/assets/Loupe.icns" "$DMG_STAGING/.VolumeIcon.icns"
    SetFile -c icnC "$DMG_STAGING/.VolumeIcon.icns" 2>/dev/null || true
    SetFile -a C "$DMG_STAGING" 2>/dev/null || true
fi

hdiutil create -volname "Loupe" -srcfolder "$DMG_STAGING" -ov -format UDZO "$CORE_DIR/dist/Loupe.dmg"
rm -rf "$DMG_STAGING"
DMG_SIZE=$(du -h "$CORE_DIR/dist/Loupe.dmg" | cut -f1)
echo "✓ DMG created: $CORE_DIR/dist/Loupe.dmg ($DMG_SIZE)"

# 9. Generate SHA-256 checksums
(
    cd "$CORE_DIR/dist"
    shasum -a 256 Loupe.dmg Loupe-macOS.zip > checksums.txt
)
echo "✓ Checksums generated:"
cat "$CORE_DIR/dist/checksums.txt"

# 10. Sync output to loupe-dist/dist/
mkdir -p "$DIST_DIR/dist"
cp -f "$CORE_DIR/dist/Loupe.dmg" "$DIST_DIR/dist/"
cp -f "$CORE_DIR/dist/Loupe-macOS.zip" "$DIST_DIR/dist/"
cp -f "$CORE_DIR/dist/checksums.txt" "$DIST_DIR/dist/"
rm -rf "$DIST_DIR/dist/Loupe.app"
cp -R "$CORE_DIR/dist/Loupe.app" "$DIST_DIR/dist/"

# 11. Cleanup temporary build artifacts in core repository
if [ "$CORE_DIR" != "$DIST_DIR" ]; then
    echo "🧹 Cleaning up temporary build artifacts in core repository..."
    rm -rf "$CORE_DIR/build" "$CORE_DIR/dist" "$CORE_DIR/assets" "$CORE_DIR/Loupe.spec" "$CORE_DIR/loupe/ui/macos_helper.dylib"
fi

echo ""
echo "============================================="
echo "🎉 Build finished successfully!"
echo "   • .app: $DIST_DIR/dist/Loupe.app"
echo "   • .dmg: $DIST_DIR/dist/Loupe.dmg ($DMG_SIZE)"
echo "   • .zip: $DIST_DIR/dist/Loupe-macOS.zip ($ZIP_SIZE)"
echo "   • dist: $DIST_DIR/dist/"
echo "============================================="
