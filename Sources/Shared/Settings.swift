import Foundation

/// What the Finder extension needs to draw one menu item.
struct MenuEntry {
    let id: String
    let title: String
    let symbol: String
}

/// Settings live in the helper app's preferences domain. The app writes them; the sandboxed
/// extension reads them through a read-only `shared-preference` entitlement for this domain.
enum Prefs {
    static let domain = "local.rightclick"
    static let urlScheme = "rightclick-newfile"

    static func value(_ key: String) -> Any? {
        CFPreferencesCopyAppValue(key as CFString, domain as CFString)
    }

    static func set(_ key: String, _ value: Any?) {
        CFPreferencesSetAppValue(key as CFString, value.map { $0 as AnyObject }, domain as CFString)
    }

    static func synchronize() {
        CFPreferencesAppSynchronize(domain as CFString)
    }

    static var useSubmenu: Bool {
        get { (value("submenu") as? Bool) ?? true }
        set { set("submenu", newValue) }
    }

    static var renameAfterCreate: Bool {
        get { (value("rename") as? Bool) ?? false }
        set { set("rename", newValue) }
    }

    /// All template ids the user has seen, in menu order.
    static var order: [String]? {
        get { value("order") as? [String] }
        set { set("order", newValue) }
    }

    /// Ids switched on. `nil` until the user changes something.
    static var enabled: [String]? {
        get { value("enabled") as? [String] }
        set { set("enabled", newValue) }
    }

    static func saveMenu(_ entries: [MenuEntry]) {
        set("menu", entries.map { ["id": $0.id, "title": $0.title, "symbol": $0.symbol] })
        synchronize()
    }

    /// The menu to show. Before the app has ever saved one, the default built-in types.
    static func menuEntries() -> [MenuEntry] {
        synchronize()
        guard let saved = value("menu") as? [[String: String]] else {
            return Catalog.builtIn.filter(\.defaultOn).map { MenuEntry(id: $0.id, title: $0.title, symbol: $0.symbol) }
        }
        return saved.compactMap { item in
            guard let id = item["id"] else { return nil }
            // Built-in titles come from the catalogue so they follow the current system language.
            if let template = Catalog.builtIn(id: id) {
                return MenuEntry(id: id, title: template.title, symbol: template.symbol)
            }
            guard let title = item["title"] else { return nil }
            return MenuEntry(id: id, title: title, symbol: item["symbol"] ?? "doc")
        }
    }
}
