#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-release}"
REQUESTED_IDENTITY="${CODESIGN_IDENTITY:-auto}"

if [[ "$CONFIG" != "debug" && "$CONFIG" != "release" ]]; then
    echo "Uso: $0 [release|debug]" >&2
    exit 1
fi

resolve_identity() {
    local requested="$1"
    if [[ "$requested" == "auto" ]]; then
        local found=""
        found="$(security find-identity -v -p codesigning 2>/dev/null \
            | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' \
            | head -n 1 || true)"
        if [[ -n "$found" ]]; then
            echo "$found"
        else
            echo "-"
        fi
    else
        echo "$requested"
    fi
}

SIGN_IDENTITY="$(resolve_identity "$REQUESTED_IDENTITY")"
SIGN_MODE="ad-hoc"
if [[ "$SIGN_IDENTITY" != "-" ]]; then
    SIGN_MODE="Developer ID ($SIGN_IDENTITY)"
fi

echo "==> Identidade de assinatura: $SIGN_MODE"

CODESIGN_IDENTITY="$SIGN_IDENTITY" "$ROOT_DIR/scripts/build-app.sh" "$CONFIG"

APP_BUNDLE="$ROOT_DIR/build/NotchIsland.app"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/Resources/Info.plist")"
DMG_PATH="$ROOT_DIR/build/NotchIsland-${VERSION}.dmg"
STAGING_DIR="$ROOT_DIR/build/dmg-staging"

echo "==> Preparando staging do DMG..."
rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"
cp -R "$APP_BUNDLE" "$STAGING_DIR/NotchIsland.app"
ln -s /Applications "$STAGING_DIR/Applications"

echo "==> Criando DMG comprimido em $DMG_PATH..."
hdiutil create \
    -volname "NotchIsland" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_PATH"

rm -rf "$STAGING_DIR"

if [[ "$SIGN_IDENTITY" == "-" ]]; then
    echo "==> Assinando DMG (ad-hoc)..."
    codesign --force --sign - "$DMG_PATH"
else
    echo "==> Assinando DMG com Developer ID..."
    codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG_PATH"
fi

echo "==> Verificando integridade do DMG..."
hdiutil verify "$DMG_PATH"

echo "==> Verificando assinatura do DMG..."
codesign --verify --verbose=2 "$DMG_PATH"

DMG_SIZE="$(du -h "$DMG_PATH" | cut -f1 | xargs)"
echo "==> Pronto: $DMG_PATH ($DMG_SIZE | assinatura: $SIGN_MODE)"
