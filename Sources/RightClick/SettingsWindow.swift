import Cocoa
import SwiftUI
import FinderSync
import ApplicationServices

final class SettingsModel: ObservableObject {
    struct Row: Identifiable {
        let id: String
        let title: String
        let detail: String
        let symbol: String
        var isOn: Bool
    }

    @Published var rows: [Row] = [] { didSet { if !loading { save() } } }
    @Published var useSubmenu = Prefs.useSubmenu { didSet { Prefs.useSubmenu = useSubmenu; Prefs.synchronize() } }
    @Published var renameAfterCreate = Prefs.renameAfterCreate {
        didSet {
            Prefs.renameAfterCreate = renameAfterCreate
            Prefs.synchronize()
            if renameAfterCreate && !AXIsProcessTrusted() {
                // Shows the system prompt that leads to Privacy & Security → Accessibility.
                let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
                _ = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary)
            }
        }
    }
    @Published var extensionEnabled = FIFinderSyncController.isExtensionEnabled
    private var loading = false

    init() { reload() }

    /// Built-in types plus whatever is in the templates folder, in the saved order.
    /// Types never seen before go to the end; new custom templates start switched on.
    static func currentRows() -> [Row] {
        try? FileManager.default.createDirectory(at: Paths.customTemplates, withIntermediateDirectories: true)
        let all = Catalog.builtIn + Catalog.custom(in: Paths.customTemplates)
        let order = Prefs.order ?? []
        let enabled = Prefs.enabled.map(Set.init)
        let known = Set(order)
        let rank = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        let sorted = all.enumerated().sorted { a, b in
            (rank[a.element.id] ?? order.count + a.offset) < (rank[b.element.id] ?? order.count + b.offset)
        }
        return sorted.map { _, template in
            let isOn = known.contains(template.id) ? (enabled?.contains(template.id) ?? template.defaultOn) : template.defaultOn
            return Row(id: template.id, title: template.title, detail: template.ext.isEmpty ? "" : ".\(template.ext)",
                       symbol: template.symbol, isOn: isOn)
        }
    }

    static func store(_ rows: [Row]) {
        Prefs.order = rows.map(\.id)
        Prefs.enabled = rows.filter(\.isOn).map(\.id)
        Prefs.saveMenu(rows.filter(\.isOn).map { MenuEntry(id: $0.id, title: $0.title, symbol: $0.symbol) })
    }

    /// Rewrites the saved menu from the templates folder, without changing the user's choices.
    static func refreshSavedMenu() {
        guard Prefs.order != nil else { return } // untouched settings: the extension uses its defaults
        store(currentRows())
    }

    func reload() {
        loading = true
        rows = Self.currentRows()
        extensionEnabled = FIFinderSyncController.isExtensionEnabled
        loading = false
        if Prefs.order != nil { save() }
    }

    private func save() { Self.store(rows) }
}

struct SettingsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: model.extensionEnabled ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundColor(model.extensionEnabled ? .green : .orange)
                Text(model.extensionEnabled
                     ? L10n.t("The Finder extension is on.", "Finder 扩展已启用。")
                     : L10n.t("The Finder extension is off. Turn on RightClick in System Settings.",
                              "Finder 扩展未启用。请在系统设置中打开 RightClick。"))
                    .fixedSize(horizontal: false, vertical: true)
                Spacer()
                Button(L10n.t("Open Extension Settings…", "打开扩展设置…")) {
                    FIFinderSyncController.showExtensionManagementInterface()
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(L10n.t("File types in the menu", "菜单中的文件类型")).font(.headline)
                List {
                    ForEach($model.rows) { $row in
                        HStack(spacing: 10) {
                            Toggle("", isOn: $row.isOn).labelsHidden()
                            Image(systemName: row.symbol).frame(width: 20)
                            Text(row.title)
                            Spacer()
                            Text(row.detail).foregroundColor(.secondary).font(.system(.body, design: .monospaced))
                        }
                        .padding(.vertical, 2)
                    }
                    .onMove { model.rows.move(fromOffsets: $0, toOffset: $1) }
                }
                .listStyle(.bordered(alternatesRowBackgrounds: true))
                Text(L10n.t("Drag to reorder. Any file you put in the templates folder is added to this list.",
                            "拖动可调整顺序。放入模板文件夹的任何文件都会出现在此列表中。"))
                    .font(.footnote).foregroundColor(.secondary)
                HStack {
                    Button(L10n.t("Open Templates Folder", "打开模板文件夹")) { NSWorkspace.shared.open(Paths.customTemplates) }
                    Button(L10n.t("Reload", "重新载入")) { model.reload() }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Toggle(L10n.t("Group the file types in a “New File” submenu", "将文件类型收进“新建文件”子菜单"),
                       isOn: $model.useSubmenu)
                Toggle(L10n.t("Start renaming the file after creating it (needs Accessibility permission)",
                              "创建后立即开始重命名（需要“辅助功能”权限）"),
                       isOn: $model.renameAfterCreate)
            }
        }
        .padding(20)
        .frame(minWidth: 520, minHeight: 560)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            model.reload()
        }
    }
}

enum SettingsWindow {
    static func make() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(model: SettingsModel())))
        window.title = "RightClick"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 540, height: 600))
        window.center()
        return window
    }
}
