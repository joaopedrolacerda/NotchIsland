import AppKit
import NotchIslandCore

@MainActor
final class StatusBarController: NSObject, NSMenuDelegate {
    private let viewModel: NotchViewModel
    private let windowController: NotchWindowController
    private let statusItem: NSStatusItem
    private let menu = NSMenu()

    init(viewModel: NotchViewModel, windowController: NotchWindowController) {
        self.viewModel = viewModel
        self.windowController = windowController
        self.statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        if let button = statusItem.button {
            let image = NSImage(
                systemSymbolName: "rectangle.topthird.inset.filled",
                accessibilityDescription: "NotchIsland"
            )
            image?.isTemplate = true
            button.image = image
            button.toolTip = "NotchIsland"
        }

        menu.delegate = self
        statusItem.menu = menu
        refreshMenu()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        refreshMenu()
    }

    func refreshMenu() {
        menu.removeAllItems()

        let expandTitle = viewModel.isExpanded ? "Recolher Ilha" : "Expandir Ilha"
        let expandItem = NSMenuItem(title: expandTitle, action: #selector(toggleExpanded), keyEquivalent: "")
        expandItem.target = self
        menu.addItem(expandItem)

        let pinItem = NSMenuItem(title: "Fixar Aberta", action: #selector(togglePinned), keyEquivalent: "")
        pinItem.target = self
        pinItem.state = viewModel.isPinned ? .on : .off
        menu.addItem(pinItem)

        let quickNoteItem = NSMenuItem(title: "Nova Nota Rápida", action: #selector(openQuickNote), keyEquivalent: "")
        quickNoteItem.target = self
        menu.addItem(quickNoteItem)

        let stickyItem = NSMenuItem(title: "Novo Post-it", action: #selector(openSticky), keyEquivalent: "")
        stickyItem.target = self
        menu.addItem(stickyItem)

        menu.addItem(.separator())

        let pomodoroTitle = viewModel.pomodoro.snapshot.isRunning
            ? "Pomodoro: Pausar"
            : "Pomodoro: Iniciar"
        let pomodoroToggle = NSMenuItem(title: pomodoroTitle, action: #selector(togglePomodoro), keyEquivalent: "")
        pomodoroToggle.target = self
        menu.addItem(pomodoroToggle)

        let pomodoroReset = NSMenuItem(title: "Reiniciar Pomodoro", action: #selector(resetPomodoro), keyEquivalent: "")
        pomodoroReset.target = self
        menu.addItem(pomodoroReset)

        menu.addItem(.separator())

        let themeMenuItem = NSMenuItem(title: "Tema", action: nil, keyEquivalent: "")
        let themeSubmenu = NSMenu()
        for theme in NotchTheme.allCases {
            let item = NSMenuItem(title: theme.displayName, action: #selector(selectTheme(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = theme.rawValue
            item.state = (viewModel.selectedTheme == theme) ? .on : .off
            themeSubmenu.addItem(item)
        }
        themeMenuItem.submenu = themeSubmenu
        menu.addItem(themeMenuItem)

        let screens = windowController.availableScreens()
        if !screens.isEmpty {
            let screenMenuItem = NSMenuItem(title: "Tela", action: nil, keyEquivalent: "")
            let screenSubmenu = NSMenu()
            let currentID = windowController.currentScreenID()
            for screen in screens {
                let item = NSMenuItem(title: screen.name, action: #selector(selectScreen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = NSNumber(value: screen.id)
                item.state = (screen.id == currentID) ? .on : .off
                screenSubmenu.addItem(item)
            }
            screenMenuItem.submenu = screenSubmenu
            menu.addItem(screenMenuItem)
            menu.addItem(.separator())
        }

        viewModel.launchAtLogin.refreshStatus()
        let launchItem = NSMenuItem(
            title: "Abrir ao iniciar o Mac",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchItem.target = self
        launchItem.state = viewModel.launchAtLogin.isEnabled ? .on : .off
        menu.addItem(launchItem)

        if viewModel.launchAtLogin.requiresSystemApproval {
            let approveItem = NSMenuItem(
                title: "Aprovar nos Ajustes do Sistema…",
                action: #selector(openLoginItemsSettings),
                keyEquivalent: ""
            )
            approveItem.target = self
            menu.addItem(approveItem)
        }

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Encerrar NotchIsland", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    @objc private func toggleExpanded() {
        if viewModel.isExpanded {
            viewModel.isPinned = false
            viewModel.collapse()
        } else {
            viewModel.expand()
        }
    }

    @objc private func togglePinned() {
        viewModel.togglePin()
    }

    @objc private func openQuickNote() {
        viewModel.openQuickNoteComposer()
    }

    @objc private func openSticky() {
        viewModel.openStickyComposer()
    }

    @objc private func togglePomodoro() {
        viewModel.pomodoro.toggle()
    }

    @objc private func resetPomodoro() {
        viewModel.pomodoro.reset()
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let theme = NotchTheme(rawValue: raw) else {
            return
        }
        viewModel.selectedTheme = theme
    }

    @objc private func selectScreen(_ sender: NSMenuItem) {
        guard let num = sender.representedObject as? NSNumber else { return }
        windowController.selectScreen(displayID: CGDirectDisplayID(num.uint32Value))
    }

    @objc private func toggleLaunchAtLogin() {
        viewModel.launchAtLogin.toggle()
    }

    @objc private func openLoginItemsSettings() {
        viewModel.launchAtLogin.openLoginItemsSettings()
    }

    @objc private func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
