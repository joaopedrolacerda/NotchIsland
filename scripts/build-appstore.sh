#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -z "${DEVELOPER_DIR:-}" && -d "/Applications/Xcode.app/Contents/Developer" ]]; then
    export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
fi

EXTRA_FLAGS=()
if [[ -n "${SWIFT_BUILD_FLAGS:-}" ]]; then
    read -r -a EXTRA_FLAGS <<< "$SWIFT_BUILD_FLAGS"
fi

resolve_cert() {
    local requested="$1"
    local pattern="$2"
    if [[ "$requested" == "auto" ]]; then
        security find-identity -v -p codesigning 2>/dev/null \
            | sed -n "s/.*\"\\(${pattern}[^\"]*\\)\".*/\\1/p" \
            | head -n 1 || true
    else
        echo "$requested"
    fi
}

APP_IDENTITY="$(resolve_cert "${APP_SIGN_IDENTITY:-auto}" "Apple Distribution:")"
if [[ -z "$APP_IDENTITY" ]]; then
    APP_IDENTITY="-"
    echo "Aviso: nenhum certificado 'Apple Distribution:' encontrado — assinando ad-hoc para validação local."
fi

INSTALLER_IDENTITY="$(resolve_cert "${INSTALLER_SIGN_IDENTITY:-auto}" "3rd Party Mac Developer Installer:")"

echo "==> Compilando NotchIsland (release | APP_STORE)..."
cd "$ROOT_DIR"
swift build -c release -Xswiftc -D -Xswiftc APP_STORE "${EXTRA_FLAGS[@]}"

BIN_PATH="$(swift build -c release -Xswiftc -D -Xswiftc APP_STORE "${EXTRA_FLAGS[@]}" --show-bin-path)/NotchIsland"
APPSTORE_DIR="$ROOT_DIR/build/appstore"
APP_BUNDLE="$APPSTORE_DIR/NotchIsland.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ENTITLEMENTS_PATH="$ROOT_DIR/Resources/NotchIsland-AppStore.entitlements"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/Resources/Info.plist")"
PKG_PATH="$APPSTORE_DIR/NotchIsland-${VERSION}.pkg"

echo "==> Montando bundle Mac App Store em $APP_BUNDLE..."
rm -rf "$APPSTORE_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/NotchIsland"
chmod +x "$MACOS_DIR/NotchIsland"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ROOT_DIR/Resources/AppIcon.icns" ]]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

if [[ -n "${PROVISIONING_PROFILE:-}" ]]; then
    if [[ ! -f "$PROVISIONING_PROFILE" ]]; then
        echo "Perfil de provisionamento não encontrado: $PROVISIONING_PROFILE" >&2
        exit 1
    fi
    cp "$PROVISIONING_PROFILE" "$CONTENTS_DIR/embedded.provisionprofile"
    echo "==> Provisioning profile embutido: $PROVISIONING_PROFILE"
fi

plutil -lint "$CONTENTS_DIR/Info.plist"
plutil -lint "$ENTITLEMENTS_PATH"

if [[ "$APP_IDENTITY" == "-" ]]; then
    echo "==> Assinando bundle (ad-hoc com App Sandbox entitlements)..."
    codesign --force --deep --options runtime \
        --entitlements "$ENTITLEMENTS_PATH" \
        --sign - \
        "$APP_BUNDLE"
else
    echo "==> Assinando bundle com: $APP_IDENTITY..."
    codesign --force --deep --options runtime --timestamp \
        --entitlements "$ENTITLEMENTS_PATH" \
        --sign "$APP_IDENTITY" \
        "$APP_BUNDLE"
fi

codesign --verify --deep --strict --verbose=2 "$APP_BUNDLE"

echo "==> Gerando pacote .pkg em $PKG_PATH..."
if [[ -n "$INSTALLER_IDENTITY" ]]; then
    echo "==> Assinando instalador com: $INSTALLER_IDENTITY..."
    productbuild \
        --component "$APP_BUNDLE" /Applications \
        --sign "$INSTALLER_IDENTITY" \
        "$PKG_PATH"
else
    echo "Aviso: certificado '3rd Party Mac Developer Installer:' não encontrado."
    echo "Gerando .pkg sem assinatura de instalador (para envio real à App Store, crie esse certificado no portal da Apple)."
    productbuild \
        --component "$APP_BUNDLE" /Applications \
        "$PKG_PATH"
fi

PKG_SIZE="$(du -h "$PKG_PATH" | cut -f1 | xargs)"
echo "==> Pronto: $PKG_PATH ($PKG_SIZE)"
