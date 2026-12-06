import Cocoa
import FinderSync

/// Adds "New File" to Finder's right-click menu. Sandboxed, so it only draws the menu and hands
/// the chosen type and folder to the helper app, which creates the file.
@objc(RightClickSync)
final class RightClickSync: FIFinderSync {
    private var shownEntries: [MenuEntry] = []
    private var targetIsSelection = false

    override init() {
        super.init()
        watchVolumes()
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(watchVolumes), name: NSWorkspace.didMountNotification, object: nil)
        center.addObserver(self, selector: #selector(watchVolumes), name: NSWorkspace.didUnmountNotification, object: nil)
    }

    /// Finder only asks about folders under the URLs listed here; "/" does not cover other volumes.
    @objc private func watchVolumes() {
        var roots = [URL(fileURLWithPath: "/")]
        roots += FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: nil, options: [.skipHiddenVolumes]) ?? []
        FIFinderSyncController.default().directoryURLs = Set(roots)
    }

    // MARK: Toolbar button

    override var toolbarItemName: String { L10n.newFile }
    override var toolbarItemToolTip: String { L10n.t("Create a new file in this folder", "在此文件夹中新建文件") }
    override var toolbarItemImage: NSImage { Self.symbol("doc.badge.plus") ?? NSImage() }

    // MARK: Menu

    override func menu(for menuKind: FIMenuKind) -> NSMenu? {
        switch menuKind {
        case .contextualMenuForContainer, .toolbarItemMenu:
            targetIsSelection = false
        case .contextualMenuForItems:
            guard selectedFolder() != nil else { return nil }
            targetIsSelection = true
        default:
            return nil
        }

        shownEntries = Prefs.menuEntries()
        guard !shownEntries.isEmpty else { return nil }

        let menu = NSMenu(title: "")
        // The toolbar button already is the "New File" menu, so it never needs a submenu.
        let nested = Prefs.useSubmenu && menuKind != .toolbarItemMenu
        let list = nested ? NSMenu(title: L10n.newFile) : menu
        for (index, entry) in shownEntries.enumerated() {
            let title = nested || menuKind == .toolbarItemMenu ? entry.title : L10n.new(entry.title)
            let item = list.addItem(withTitle: title, action: #selector(createFile(_:)), keyEquivalent: "")
            item.tag = index
            item.image = Self.symbol(entry.symbol)
        }
        if nested {
            let parent = menu.addItem(withTitle: L10n.newFile, action: nil, keyEquivalent: "")
            parent.image = Self.symbol("doc.badge.plus")
            parent.submenu = list
        }
        return menu
    }

    /// Finder sends the click back with only the item's tag and title, so the type is found by tag.
    @objc private func createFile(_ sender: NSMenuItem) {
        guard shownEntries.indices.contains(sender.tag) else { return }
        let folder = targetIsSelection ? selectedFolder() : FIFinderSyncController.default().targetedURL()
        guard let folder else { return }

        var link = URLComponents()
        link.scheme = Prefs.urlScheme
        link.host = "create"
        link.queryItems = [
            URLQueryItem(name: "id", value: shownEntries[sender.tag].id),
            URLQueryItem(name: "dir", value: folder.path),
        ]
        // URLComponents leaves "+" alone, but query decoders may read it as a space.
        link.percentEncodedQuery = link.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        if let url = link.url { NSWorkspace.shared.open(url) }
    }

    /// The selection, when it is exactly one plain folder (not an app or other package).
    private func selectedFolder() -> URL? {
        guard let items = FIFinderSyncController.default().selectedItemURLs(), items.count == 1, let url = items.first,
              let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
              values.isDirectory == true, values.isPackage != true else { return nil }
        return url
    }

    private static func symbol(_ name: String) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)
    }
}
