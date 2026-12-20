# NotchIsland

App nativo para macOS (Swift + SwiftUI + AppKit) que transforma o notch do MacBook em uma ilha interativa estilo Dynamic Island.

## Download

Baixe a versão mais recente (`.dmg` **assinado com Developer ID e notarizado pela Apple**) em:

**[Releases → NotchIsland](https://github.com/joaopedrolacerda/NotchIsland/releases/latest)**

Abra o arquivo `.dmg` e arraste **NotchIsland.app** para a pasta **Aplicativos**.

## Funcionalidades

- **Controles de mídia (Spotify e Apple Music):** capa do álbum, título/artista, barra de progresso clicável (seek), anterior, play/pause, próxima e atalhos para abrir o app quando estiver ocioso. Nunca abre os players automaticamente.
- **Timer Pomodoro:** modos Foco (25 min), Pausa Curta (5 min) e Pausa Longa (15 min), anel de progresso, ajuste rápido (`-5m` / `+5m`), contador de sessões, aviso sonoro e expansão automática (*peek*) ao concluir.
- **Próximos eventos do Calendário (EventKit):** lista compromissos de hoje e amanhã com cor do calendário, tempo relativo e botão **Entrar** de 1 clique para links de Google Meet, Zoom, Teams, Webex e FaceTime.
- **Notas Rápidas (Apple Notes):** rascunho persistente direto na ilha do notch com atalho `⌘↵` para salvar na pasta *Notas Rápidas* / *Quick Notes* (ou pasta padrão do app Notas), lista de notas recentes, botão `+` para anexar o rascunho a uma nota existente e clique para abrir no Notas.
- **Post-its / Lembretes:** mural colorido dentro da ilha (5 cores, fixar no topo, concluir, limpar concluídos) salvo em `~/Library/Application Support/NotchIsland/stickies.json`, com opção de **fixar na tela** como post-it flutuante arrastável e editável.
- **Ícone na barra de menus:** expandir/recolher, fixar aberta, abrir *Nova Nota Rápida* ou *Novo Post-it*, controlar o Pomodoro, escolher tela, **trocar tema** e ativar/desativar **Abrir ao iniciar o Mac** (habilitado por padrão na primeira execução).
- **Temas:** 5 temas escuros com troca ao vivo direto na ilha (botão paleta) ou pela barra de menus — *Obsidiana*, *Meia-Noite*, *Aurora*, *Pôr do Sol* e *Grafite*.

## Requisitos

- macOS 14.0 ou superior (Apple Silicon)
- Swift 6 (Command Line Tools ou Xcode) para compilar do código-fonte

## Como compilar e rodar

```bash
git clone https://github.com/joaopedrolacerda/NotchIsland.git
cd NotchIsland

# Rodar os testes unitários do módulo core
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift test

# Gerar e assinar (ad-hoc) o bundle build/NotchIsland.app
./scripts/build-app.sh

# Para build otimizado de release:
# ./scripts/build-app.sh release

# Para compilar em release e instalar em /Applications/NotchIsland.app:
# ./scripts/build-app.sh release --install

# Gerar e assinar um instalador DMG em build/NotchIsland-<versão>.dmg
# (usa Developer ID Application automaticamente se disponível; caso contrário, assina ad-hoc)
./scripts/build-dmg.sh

# Para forçar um certificado Developer ID específico (distribuição externa / notarização):
# CODESIGN_IDENTITY="Developer ID Application: Seu Nome (TEAMID)" ./scripts/build-dmg.sh

# Abrir o aplicativo
open build/NotchIsland.app
```

## Publicação na Mac App Store

A build adaptada para **App Sandbox** (`.pkg` assinado com `Apple Distribution`) pode ser gerada com `./scripts/build-appstore.sh`. Veja o checklist completo em [docs/APP_STORE.md](docs/APP_STORE.md).

## Permissões do macOS (primeiro uso)

- **Calendários:** clique em *Permitir acesso ao Calendário* dentro da ilha para autorizar a leitura local dos seus eventos via EventKit.
- **Automação (Spotify / Apple Music / Notas):** ao controlar a reprodução ou sincronizar/salvar notas pela primeira vez, o macOS pedirá permissão em **Ajustes do Sistema → Privacidade e Segurança → Automação**.

## Privacidade

O NotchIsland roda 100% localmente e não coleta dados. Consulte a [Política de Privacidade](PRIVACY.md).

## Licença

Distribuído sob a licença [MIT](LICENSE).
