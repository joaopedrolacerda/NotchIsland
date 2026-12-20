#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CONFIG="${1:-debug}"
INSTALL_FLAG="${2:-}"

if [[ "$CONFIG" != "debug" && "$CONFIG" != "release" ]]; then
    echo "Uso: $0 [debug|release] [--install]" >&2
    exit 1
fi

if [[ -n "$INSTALL_FLAG" && "$INSTALL_FLAG" != "--install" ]]; then
    echo "Uso: $0 [debug|release] [--install]" >&2
    exit 1
fi

if [[ -z "${DEVELOPER_DIR:-}" && -d "/Applications/Xcode.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi

EXTRA_FLAGS=()
if [[ -n "${SWIFT_BUILD_FLAGS:-}" ]]; then
    read -r -a EXTRA_FLAGS <<< "$SWIFT_BUILD_FLAGS"
fi

echo "==> Compilando NotchIsland ($CONFIG)..."
cd "$ROOT_DIR"
swift build -c "$CONFIG" "${EXTRA_FLAGS[@]}"

BIN_PATH="$(swift build -c "$CONFIG" "${EXTRA_FLAGS[@]}" --show-bin-path)/NotchIsland"
APP_BUNDLE="$ROOT_DIR/build/NotchIsland.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "==> Montando bundle em $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/NotchIsland"
chmod +x "$MACOS_DIR/NotchIsland"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

SIGN_IDENTITY="${CODESIGN_IDENTITY:--}"
ENTITLEMENTS_PATH="$ROOT_DIR/Resources/NotchIsland.entitlements"
if [[ "$SIGN_IDENTITY" == "-" ]]; then
    echo "==> Assinando ad-hoc..."
    codesign --force --deep --sign - "$APP_BUNDLE"
else
    echo "==> Assinando com identidade: $SIGN_IDENTITY..."
    codesign --force --deep --options runtime --timestamp \
        --entitlements "$ENTITLEMENTS_PATH" \
        --sign "$SIGN_IDENTITY" \
        "$APP_BUNDLE"
fi

echo "==> Verificando assinatura..."
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Pronto: $APP_BUNDLE"

if [[ "$INSTALL_FLAG" == "--install" ]]; then
    if [[ -w "/Applications" ]]; then
        DEST_APP="/Applications/NotchIsland.app"
    else
        mkdir -p "$HOME/Applications"
        DEST_APP="$HOME/Applications/NotchIsland.app"
    fi
    echo "==> Instalando em $DEST_APP..."
    rm -rf "$DEST_APP"
    cp -R "$APP_BUNDLE" "$DEST_APP"
    codesign --verify --verbose=2 "$DEST_APP"
    echo "==> Instalado: $DEST_APP"
fi
