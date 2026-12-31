import AppKit
import CoreServices
import SwiftUI

@main
struct NotchFitApp {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        withExtendedLifetime(delegate) { app.run() }
    }
}

final class PreviewDisplay: ObservableObject {
    @Published private(set) var metrics = MenuBarDisplayMetrics.fallback
    func update(screen: NSScreen?) { metrics = MenuBarDisplayMetrics.read(screen: screen) }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var window: NSWindow?
    private var model: SettingsViewModel?
    private var mockService: MockPreferenceService?
    private let previewDisplay = PreviewDisplay()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = ProcessInfo.processInfo.arguments
        #if DEBUG
        let useMock = true
        #else
        let useMock = arguments.contains("--mock")
        #endif
        let service: PreferenceService
        let backup: BackupStore
        if useMock {
            let mock = MockPreferenceService()
            mockService = mock
            service = mock
            backup = MemoryBackupStore()
        } else {
            service = DefaultsPreferenceService()
            let root = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            backup = FileBackupStore(url: root.appendingPathComponent("NotchFit/original-settings.json"))
        }
        let model = SettingsViewModel(engine: PreferenceEngine(service: service, backup: backup), mock: useMock)
        self.model = model
        model.quit = { NSApp.terminate(nil) }
        model.presentLogoutConfirmation = { [weak self] in self?.showLogoutConfirmation() }
        model.requestLogout = {
            // Debug and --mock must never send a real logout event.
            guard !useMock else { return }
            try Self.requestSystemLogout()
        }
        installMenu()
        let controller = NSHostingController(rootView: MainView(model: model, onAbout: { [weak self] in self?.showAbout(nil) }, previewDisplay: previewDisplay))
        let window = NSWindow(contentViewController: controller)
        window.title = "NotchFit"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 480, height: 680))
        window.contentMinSize = NSSize(width: 460, height: 510)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        self.window = window
        window.makeKeyAndOrderFront(nil)
        previewDisplay.update(screen: window.screen)
        NSApp.activate(ignoringOtherApps: true)
        model.load { [weak self] in
            if useMock { self?.runLifecycleProbe(arguments: arguments) }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        (model?.busy == true || model?.pendingLogoutQuit != nil) ? .terminateCancel : .terminateNow
    }
    func windowShouldClose(_ sender: NSWindow) -> Bool { model?.busy != true && model?.pendingLogoutQuit == nil }
    func windowDidChangeScreen(_ notification: Notification) {
        previewDisplay.update(screen: (notification.object as? NSWindow)?.screen)
    }
    func windowDidChangeScreenProfile(_ notification: Notification) {
        previewDisplay.update(screen: (notification.object as? NSWindow)?.screen)
    }

    private func showLogoutConfirmation() {
        guard let window, let model, model.pendingLogoutQuit != nil else { return }
        let alert = NSAlert()
        alert.alertStyle = .informational
        alert.messageText = "Settings Saved Successfully"
        alert.informativeText = "Log out and log back in to apply the menu bar changes. You can log out now or continue working and apply them at your next login.\n\nSave your open documents before logging out."
        if model.mock {
            alert.informativeText += "\n\nMock mode: no real logout will occur."
        }
        // Later is the safe default (Return); only an explicit click on Log Out Now requests logout.
        alert.addButton(withTitle: "Later")
        alert.addButton(withTitle: "Log Out Now").keyEquivalent = ""
        alert.beginSheetModal(for: window) { [weak model] response in
            model?.resolveLogout(now: response == .alertSecondButtonReturn)
        }
    }

    private static func requestSystemLogout() throws {
        // Apple's documented normal logout event. No forced termination, keyboard
        // simulation, root access, helper process, or wait for the session to end.
        let event = NSAppleEventDescriptor(eventClass: AEEventClass(kCoreEventClass),
            eventID: AEEventID(kAELogOut),
            targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: "com.apple.loginwindow"),
            returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
        guard let descriptor = event.aeDesc else {
            throw PreferenceError(message: "Could not create the logout request.")
        }
        let status = AESendMessage(descriptor, nil, AESendMode(kAENoReply | kAECanInteract), 300)
        guard status == noErr else {
            throw PreferenceError(message: "macOS returned error \(status).")
        }
    }

    @objc private func showAbout(_ sender: Any?) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.lineSpacing = 3
        let credits = NSMutableAttributedString(
            string: "NAME: Sittichai Taykum\nNetwork Engineer\nCCIE # 67220\nGitHub: NotchFit Releases",
            attributes: [
                .font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                .foregroundColor: NSColor.labelColor,
                .paragraphStyle: paragraph
            ]
        )
        let githubRange = (credits.string as NSString).range(of: "NotchFit Releases")
        if let url = URL(string: "https://github.com/neunglab/NotchFit/releases") {
            credits.addAttribute(.link, value: url, range: githubRange)
        }

        let release = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "Unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "Unknown"
        NSApp.orderFrontStandardAboutPanel(options: [
            .applicationName: "NotchFit",
            .applicationIcon: NSApp.applicationIconImage as Any,
            .applicationVersion: release,
            .version: build,
            .credits: credits
        ])
    }

    private func installMenu() {
        let menu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu(title: "NotchFit")
        let about = NSMenuItem(title: "About NotchFit", action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit NotchFit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        menu.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        menu.addItem(editItem)
        NSApp.mainMenu = menu
    }

    // Opt-in mock-only probes exercise actual AppKit lifecycle without touching macOS defaults.
    private func runLifecycleProbe(arguments: [String]) {
        guard let model, let window else { return }
        guard let flag = arguments.first(where: { $0.hasPrefix("--probe=") }) else { return }
        switch flag {
        case "--probe=close":
            print("PROBE final-window-close"); fflush(stdout)
            window.performClose(nil)
        case "--probe=apply-quit":
            model.usePreset(6, 4)
            model.apply(quitAfter: true) { result in
                print("PROBE verified=\(result.succeeded)"); fflush(stdout)
                model.resolveLogout(now: false)
            }
            print("PROBE close-blocked=\(!windowShouldClose(window)) quit-blocked=\(applicationShouldTerminate(NSApp) == .terminateCancel)"); fflush(stdout)
        case "--probe=failure":
            mockService?.beforeSet = { key, value in
                if key == .padding && value == .integer(4) { throw PreferenceError(message: "Injected failure") }
            }
            model.usePreset(6, 4)
            model.apply(quitAfter: true) { result in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    print("PROBE failed=\(!result.succeeded) open=\(window.isVisible) rollback=\(result.current == .custom(12, 8))"); fflush(stdout)
                    window.performClose(nil)
                }
            }
        case "--probe=idle":
            print("PROBE ready"); fflush(stdout)
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { window.performClose(nil) }
        case "--probe=startup":
            print("PROBE ready"); fflush(stdout)
            window.performClose(nil)
        default: break
        }
    }
}
