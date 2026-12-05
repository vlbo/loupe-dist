#!/usr/bin/env bash
#
# SQLeazy macOS release pipeline.
#
# Usage:  bash scripts/release_macos.sh <version> [changelog text]
# Example: bash scripts/release_macos.sh 0.2.0 "Fixes DDL handling and Arrow types"
#
# Steps:
#   1. Bumps __version__ in the core repo, commits, tags vX.Y.Z, pushes
#   2. Builds SQLeazy.app / .dmg / .zip via build_macos.sh
#   3. Creates a GitHub Release on the dist repo with assets and SHA-256
#      checksums in the notes (the in-app updater verifies them)
#
set -e

VERSION="$1"
CHANGELOG="${2:-}"
if [ -z "$VERSION" ]; then
    echo "Usage: bash scripts/release_macos.sh <version> [changelog]"
    exit 1
fi
TAG="v$VERSION"

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
DIST_DIR="$( cd "$SCRIPT_DIR/.." && pwd )"
CORE_DIR="$( cd "$DIST_DIR/../sqleazy" && pwd )"
if [ ! -f "$CORE_DIR/main.py" ]; then
    echo "❌ Core repo not found at $CORE_DIR"
    exit 1
fi

echo "============================================="
echo "   SQLeazy Release $TAG"
echo "============================================="

# 1. Bump version in core
INIT_FILE="$CORE_DIR/sqleazy/__init__.py"
CURRENT=$(grep -o '__version__ = "[^"]*"' "$INIT_FILE" | cut -d'"' -f2)
echo "✓ Current version: $CURRENT → $VERSION"
sed -i '' "s/__version__ = \"$CURRENT\"/__version__ = \"$VERSION\"/" "$INIT_FILE"

cd "$CORE_DIR"
if ! git diff --quiet || ! git diff --cached --quiet; then
    git add -A
    git commit -m "chore(release): $TAG"
fi
if git rev-parse "$TAG" >/dev/null 2>&1; then
    echo "❌ Tag $TAG already exists in core repo"
    exit 1
fi
git tag "$TAG"
git push origin main --tags
echo "✓ Core repo tagged and pushed: $TAG"

# 2. Build
bash "$SCRIPT_DIR/build_macos.sh" "$CORE_DIR"

# 3. GitHub Release on the dist repo
ZIP="$DIST_DIR/dist/SQLeazy-macOS.zip"
DMG="$DIST_DIR/dist/SQLeazy.dmg"
SUMS="$DIST_DIR/dist/checksums.txt"
for f in "$ZIP" "$DMG" "$SUMS"; do
    [ -f "$f" ] || { echo "❌ Missing artifact: $f"; exit 1; }
done

NOTES_FILE="$(mktemp)"
{
    if [ -n "$CHANGELOG" ]; then
        echo "## What's New"
        echo ""
        echo "$CHANGELOG"
        echo ""
    fi
    echo "## Downloads"
    echo ""
    echo "- **SQLeazy.dmg** — installer (drag to Applications)"
    echo "- **SQLeazy-macOS.zip** — used by in-app auto-update"
    echo ""
    echo "## SHA-256 Checksums"
    echo ""
    echo '```'
    # ZIP checksum first: older clients take the first hash in the notes
    grep "SQLeazy-macOS.zip" "$SUMS" || true
    grep -v "SQLeazy-macOS.zip" "$SUMS" || true
    echo '```'
} > "$NOTES_FILE"

cd "$DIST_DIR"
if git rev-parse "$TAG" >/dev/null 2>&1; then
    echo "❌ Tag $TAG already exists in dist repo"
    exit 1
fi

# version.json: unmetered fallback for the in-app update checker
# (raw.githubusercontent.com is not subject to the GitHub API rate limit)
REPO_SLUG="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
cat > version.json << EOF
{
  "tag_name": "$TAG",
  "name": "SQLeazy $TAG",
  "body": $(python3 -c "import json,sys; print(json.dumps(open('$NOTES_FILE').read()))"),
  "published_at": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "html_url": "https://github.com/$REPO_SLUG/releases/tag/$TAG",
  "assets": [
    {
      "name": "SQLeazy-macOS.zip",
      "browser_download_url": "https://github.com/$REPO_SLUG/releases/download/$TAG/SQLeazy-macOS.zip",
      "size": $(stat -f%z "$ZIP")
    },
    {
      "name": "SQLeazy.dmg",
      "browser_download_url": "https://github.com/$REPO_SLUG/releases/download/$TAG/SQLeazy.dmg",
      "size": $(stat -f%z "$DMG")
    }
  ]
}
EOF
python3 -m json.tool version.json > /dev/null  # validate

git add version.json
git commit -am "chore(release): $TAG artifacts"
git push origin main
gh release create "$TAG" \
    --repo "$(gh repo view --json nameWithOwner -q .nameWithOwner)" \
    --title "SQLeazy $TAG" \
    --notes-file "$NOTES_FILE" \
    "$DMG" "$ZIP" "$SUMS"
rm -f "$NOTES_FILE"

# Trigger the Intel (x86_64) build on GitHub Actions; it attaches
# SQLeazy-macOS-Intel.zip / SQLeazy-Intel.dmg to this release (~15-20 min).
if gh workflow run build-macos-intel.yml --repo "$REPO_SLUG" -f version="$TAG" 2>/dev/null; then
    echo "✓ Intel (x86_64) build triggered on GitHub Actions"
else
    echo "⚠ Could not trigger the Intel build workflow (run it manually: gh workflow run build-macos-intel.yml -f version=$TAG)"
fi

echo ""
echo "============================================="
echo "🎉 Release $TAG published!"
echo "   Installed apps will detect it via Help → Check for Updates"
echo "   or automatically on next launch."
echo "============================================="
