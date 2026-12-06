import Cocoa

/// The helper app. Launched by the Finder extension through a `rightclick-newfile://` link it
/// creates one file and quits. Opened directly it shows the settings window.
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var settingsWindow: NSWindow?
    private var launchedByLink = false
    private var busy = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Keep the menu in step with the templates folder even if Settings is never opened.
        SettingsModel.refreshSavedMenu()
        let launchEvent = NSAppleEventManager.shared().currentAppleEvent
        if launchEvent?.eventID == AEEventID(kAEGetURL) { launchedByLink = true }
        // Links are delivered around launch; give one a moment to arrive before deciding.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            if !self.launchedByLink { self.showSettings() }
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        launchedByLink = true
        busy += 1
        for url in urls { handle(url) }
        // Leave time for Finder to select the file and for the rename keystroke.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            self.busy -= 1
            self.quitIfIdle()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func windowWillClose(_ notification: Notification) {
        settingsWindow = nil
        DispatchQueue.main.async { self.quitIfIdle() }
    }

    private func quitIfIdle() {
        if busy == 0 && settingsWindow == nil { NSApp.terminate(nil) }
    }

    // MARK: Creating a file

    /// `rightclick-newfile://create?id=<type id>&dir=<folder path>`. Only the type id and the
    /// folder come from the link; the name and contents are always our own.
    private func handle(_ url: URL) {
        guard url.scheme == Prefs.urlScheme, url.host == "create",
              let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let id = query.first(where: { $0.name == "id" })?.value,
              let dir = query.first(where: { $0.name == "dir" })?.value, dir.hasPrefix("/") else { return }

        guard let template = Catalog.resolve(id: id, customFolder: Paths.customTemplates) else {
            return alert(FileCreator.Failure.templateMissing(id))
        }
        do {
            let file = try FileCreator.create(template, in: URL(fileURLWithPath: dir, isDirectory: true),
                                              bundledFolder: Paths.bundledTemplates, customFolder: Paths.customTemplates)
            Reveal.select(file, startRename: Prefs.renameAfterCreate)
        } catch {
            alert(error)
        }
    }

    private func alert(_ error: Error) {
        busy += 1
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = L10n.t("The file could not be created", "无法创建文件")
        alert.informativeText = error.localizedDescription
        alert.runModal()
        busy -= 1
    }

    // MARK: Settings

    private func showSettings() {
        NSApp.setActivationPolicy(.regular)
        if settingsWindow == nil {
            let window = SettingsWindow.make()
            window.delegate = self
            settingsWindow = window
        }
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

enum Paths {
    static let support = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/RightClick", isDirectory: true)
    static let customTemplates = support.appendingPathComponent("Templates", isDirectory: true)
    static let bundledTemplates = (Bundle.main.resourceURL ?? Bundle.main.bundleURL)
        .appendingPathComponent("Templates", isDirectory: true)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
