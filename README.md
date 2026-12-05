# Loupe Distribution & Packaging

Packaging, installer scripts, and release automation for **Loupe** desktop app.

## Repository Contents
- `Loupe.spec`: PyInstaller bundle specification for macOS (.app and .dmg), Windows (.exe), and Linux.
- `scripts/build_macos.sh`: Automated macOS DMG packaging script.
- `assets/`: High-resolution icons (`Loupe.icns`, `icon_1024.png`) and packaging artwork.
- `.github/workflows/build.yml`: CI/CD workflow to build platform binaries from the core repo.

## Building macOS DMG Locally
1. Clone the core repository:
   ```bash
   git clone https://github.com/vboyarintsev/loupe.git loupe-core
   cd loupe-core
   python3 -m venv .venv && source .venv/bin/activate
   pip install -e ".[excel,analytics]"
   pip install pyinstaller dmgbuild
   ```
2. Run build:
   ```bash
   cp ../Loupe.spec .
   bash ../scripts/build_macos.sh
   ```
The resulting `Loupe.dmg` will be in `dist/`.
