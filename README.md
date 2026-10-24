# SQLeazy Distribution & Packaging

Packaging, installer scripts, and release automation for **SQLeazy** desktop app.

## Repository Contents
- `SQLeazy.spec`: PyInstaller bundle specification for macOS (.app and .dmg), Windows (.exe), and Linux.
- `scripts/build_macos.sh`: Automated macOS DMG packaging script.
- `assets/`: High-resolution icons (`SQLeazy.icns`, `icon_1024.png`) and packaging artwork.
- `.github/workflows/build.yml`: CI/CD workflow to build platform binaries from the core repo.

## Building macOS DMG Locally
1. Clone the core repository:
   ```bash
   git clone https://github.com/vboyarintsev/sqleazy.git sqleazy-core
   cd sqleazy-core
   python3 -m venv .venv && source .venv/bin/activate
   pip install -e ".[excel,analytics]"
   pip install pyinstaller dmgbuild
   ```
2. Run build:
   ```bash
   cp ../SQLeazy.spec .
   bash ../scripts/build_macos.sh
   ```
The resulting `SQLeazy.dmg` will be in `dist/`.
