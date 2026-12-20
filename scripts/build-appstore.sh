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
    local policy="${3:-}"
    if [[ "$requested" == "auto" ]]; then
        if [[ -n "$policy" ]]; then
            security find-identity -v -p "$policy" 2>/dev/null \
                | sed -n "s/.*\"\\(${pattern}[^\"]*\\)\".*/\\1/p" \
                | head -n 1 || true
        else
            security find-identity -v 2>/dev/null \
                | sed -n "s/.*\"\\(${pattern}[^\"]*\\)\".*/\\1/p" \
                | head -n 1 || true
        fi
    else
        echo "$requested"
    fi
}

find_provisioning_profile() {
    local bundle_id="$1"
    local candidate=""
    for dir in \
        "$HOME/Downloads" \
        "$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles" \
        "$HOME/Library/MobileDevice/Provisioning Profiles"; do
        [[ -d "$dir" ]] || continue
        for file in "$dir"/*.provisionprofile; do
            [[ -f "$file" ]] || continue
            if grep -q "$bundle_id" "$file" 2>/dev/null; then
                candidate="$file"
                break 2
            fi
        done
    done
    echo "$candidate"
}

APP_IDENTITY="$(resolve_cert "${APP_SIGN_IDENTITY:-auto}" "Apple Distribution:" "codesigning")"
if [[ -z "$APP_IDENTITY" ]]; then
    APP_IDENTITY="-"
    echo "Aviso: nenhum certificado 'Apple Distribution:' encontrado — assinando ad-hoc para validação local."
fi

# Note: do NOT pass '-p codesigning' here because it filters out Mac Installer Distribution certificates.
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

if [[ -d "$ROOT_DIR/Resources/Assets.xcassets" ]]; then
    echo "==> Compilando Asset Catalog (Assets.car)..."
    xcrun actool \
        --compile "$RESOURCES_DIR" \
        --platform macosx \
        --minimum-deployment-target 14.0 \
        --app-icon AppIcon \
        --output-partial-info-plist /tmp/notchisland-assetcatalog-info.plist \
        "$ROOT_DIR/Resources/Assets.xcassets"
fi

BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$ROOT_DIR/Resources/Info.plist")"
PROFILE_PATH="${PROVISIONING_PROFILE:-}"
if [[ -z "$PROFILE_PATH" ]]; then
    PROFILE_PATH="$(find_provisioning_profile "$BUNDLE_ID")"
fi

if [[ -n "$PROFILE_PATH" ]]; then
    if [[ ! -f "$PROFILE_PATH" ]]; then
        echo "Perfil de provisionamento não encontrado: $PROFILE_PATH" >&2
        exit 1
    fi
    cp "$PROFILE_PATH" "$CONTENTS_DIR/embedded.provisionprofile"
    echo "==> Provisioning profile embutido: $PROFILE_PATH"
else
    echo "Aviso: nenhum .provisionprofile encontrado para '$BUNDLE_ID' — o App Store Connect exige embedded.provisionprofile (erro 90889)."
fi

echo "==> Removendo atributos estendidos (com.apple.quarantine)..."
xattr -cr "$APP_BUNDLE"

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
    echo "==> Verificando assinatura do instalador (.pkg)..."
    pkgutil --check-signature "$PKG_PATH"
else
    echo "Aviso: certificado '3rd Party Mac Developer Installer:' não encontrado."
    echo "Gerando .pkg sem assinatura de instalador (para envio real à App Store, crie esse certificado no portal da Apple)."
    productbuild \
        --component "$APP_BUNDLE" /Applications \
        "$PKG_PATH"
fi

PKG_SIZE="$(du -h "$PKG_PATH" | cut -f1 | xargs)"
echo "==> Pronto: $PKG_PATH ($PKG_SIZE)"
