import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var viewModel: NotchViewModel?
    private var windowController: NotchWindowController?
    private var statusBarController: StatusBarController?
    private var floatingStickyManager: FloatingStickyWindowManager?
    private var screenObserver: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let vm = NotchViewModel()
        let wc = NotchWindowController(viewModel: vm)
        let sbc = StatusBarController(viewModel: vm, windowController: wc)
        let stickyManager = FloatingStickyWindowManager(controller: vm.stickies)

        vm.stickies.onFloatingStateChanged = { [weak stickyManager] in
            stickyManager?.syncWindows()
        }

        self.viewModel = vm
        self.windowController = wc
        self.statusBarController = sbc
        self.floatingStickyManager = stickyManager

        wc.show()
        vm.startServices()
        stickyManager.syncWindows()

        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.windowController?.handleScreenParametersChanged()
                self?.statusBarController?.refreshMenu()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
        }
        windowController?.tearDown()
        floatingStickyManager?.tearDown()
        viewModel?.stopServices()
    }
}
