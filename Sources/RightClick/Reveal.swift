import Cocoa
import ApplicationServices

/// Shows a freshly created file in Finder, selected, and optionally starts renaming it.
enum Reveal {
    static func select(_ file: URL, startRename: Bool) {
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        if let desktop, file.deletingLastPathComponent().standardizedFileURL.path == desktop.standardizedFileURL.path {
            // NSWorkspace would open a new window for the Desktop folder; ask Finder to select the icon in place.
            guard selectOnDesktop(file) else { return }
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([file])
        }
        if startRename { pressReturnInFinder() }
    }

    /// Needs the one-time "control Finder" permission. Without it the file is still there, just not selected.
    private static func selectOnDesktop(_ file: URL) -> Bool {
        let path = file.path.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let script = NSAppleScript(source: "tell application \"Finder\" to select (POSIX file \"\(path)\" as alias)")
        // Finder can take a moment to notice the new file.
        for _ in 0..<5 {
            var error: NSDictionary?
            script?.executeAndReturnError(&error)
            guard let error else { return true }
            if (error[NSAppleScript.errorNumber] as? Int) == -1743 { return false } // permission refused
            usleep(150_000)
        }
        return false
    }

    /// Return on a selected item starts Finder's inline rename. Only sent when Finder is in front,
    /// so the key press can never land in another app.
    private static func pressReturnInFinder() {
        guard AXIsProcessTrusted() else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == "com.apple.finder" else { return }
            let source = CGEventSource(stateID: .hidSystemState)
            for keyDown in [true, false] {
                CGEvent(keyboardEventSource: source, virtualKey: 36, keyDown: keyDown)?.post(tap: .cghidEventTap)
            }
        }
    }
}
