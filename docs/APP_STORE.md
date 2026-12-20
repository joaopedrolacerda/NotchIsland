# Publicação na Mac App Store — NotchIsland

Este guia resume o passo a passo para gerar, assinar e enviar o **NotchIsland** para a **Mac App Store**.

## O que já está pronto no projeto

- **Ícone 1024×1024:** `Resources/AppIcon-1024.png` (e `Resources/AppIcon.icns` embutido no app).
- **Info.plist:** contém `LSApplicationCategoryType = public.app-category.productivity`, `ITSAppUsesNonExemptEncryption = false`, `CFBundleIconFile = AppIcon` e descrições de privacidade em português.
- **Entitlements de App Sandbox:** `Resources/NotchIsland-AppStore.entitlements` (com `app-sandbox`, `calendars`, `network.client`, `automation.apple-events` e `scripting-targets` para Música e Notas).
- **Código compatível com Sandbox (`-D APP_STORE`):**
  - `AppleScriptRunner` usa `NSAppleScript` *in-process* (sem invocar `/usr/bin/osascript`).
  - `LaunchAtLoginController` usa exclusivamente `SMAppService.mainApp` (sem fallback em `~/Library/LaunchAgents`).
- **Script de empacotamento:** `scripts/build-appstore.sh` gera `build/appstore/NotchIsland.app` e `build/appstore/NotchIsland-1.0.0.pkg`.

## Pré-requisitos no Apple Developer / App Store Connect

1. **App ID:** registre `com.joao.NotchIsland` em https://developer.apple.com/account/resources/identifiers/list.
2. **App Store Connect:** crie o app macOS com Bundle ID `com.joao.NotchIsland` em https://appstoreconnect.apple.com.
3. **Certificados necessários no Keychain:**
   - `Apple Distribution: João pereira (G2S8YHK854)` *(já instalado)*.
   - `3rd Party Mac Developer Installer` *(necessário para assinar o `.pkg` — crie em https://developer.apple.com/account/resources/certificates/add escolhendo **Mac Installer Distribution**)*.
4. **Provisioning Profile:** crie um perfil **Mac App Store** para `com.joao.NotchIsland` e baixe o arquivo `.provisionprofile`.

## Gerar o pacote `.pkg` assinado

```bash
PROVISIONING_PROFILE="/caminho/para/NotchIsland_AppStore.provisionprofile" \
  ./scripts/build-appstore.sh
```

O script detecta automaticamente os certificados `Apple Distribution:` e `3rd Party Mac Developer Installer:` no Keychain, assina o `.app` com os entitlements de sandbox e gera:

`build/appstore/NotchIsland-1.0.0.pkg`

## Enviar para o App Store Connect

1. Abra o app **Transporter** (disponível na Mac App Store).
2. Arraste `build/appstore/NotchIsland-1.0.0.pkg` e clique em **Entregar**.
3. No App Store Connect, selecione a build, envie screenshots, adicione o ícone `Resources/AppIcon-1024.png` (se solicitado) e preencha as notas de revisão.

## Dicas importantes para o App Review

- **Apple Events / Scripting Targets:** explique nas notas de revisão que o usuário aciona manualmente o controle de mídia (Apple Music / Spotify) e a sincronização/salvamento no app Notas.
- **Spotify na Mac App Store:** caso o App Review recuse acesso a `com.spotify.client` sem *temporary exception* (`com.apple.security.temporary-exception.apple-events`), adicione a exceção justificada ou restrinja a build da Mac App Store ao Apple Music/Notas.
- **Calendários:** o app só solicita permissão quando o usuário clica em *Permitir acesso ao Calendário*.
- **Launch at Login:** usa exclusivamente `SMAppService.mainApp`, que o usuário pode ativar/desativar pelo ícone da barra de menus.
