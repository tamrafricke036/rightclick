import Foundation

/// Two-language strings, following the system language.
enum L10n {
    static let isChinese = (Locale.preferredLanguages.first ?? "en").hasPrefix("zh")
    static func t(_ en: String, _ zh: String) -> String { isChinese ? zh : en }

    static var newFile: String { t("New File", "新建文件") }
    static var untitled: String { t("Untitled", "未命名") }
    static func new(_ title: String) -> String { isChinese ? "新建\(title)" : "New \(title)" }
}

/// One kind of file the menu can create.
struct FileTemplate {
    enum Content {
        case empty
        case text(String)
        /// A file shipped in the app's `Resources/Templates` folder.
        case bundled(String)
        /// A file the user put in the custom templates folder.
        case custom(String)
    }

    let id: String
    let title: String
    let ext: String
    let symbol: String
    let content: Content
    let defaultOn: Bool

    /// File name without extension for a new file of this type.
    var baseName: String {
        if case .custom(let file) = content {
            let stem = (file as NSString).deletingPathExtension
            return stem.isEmpty ? file : stem
        }
        return L10n.untitled
    }
}

enum Catalog {
    static let customPrefix = "custom:"

    static let builtIn: [FileTemplate] = [
        FileTemplate(id: "txt", title: L10n.t("Text File", "文本文件"), ext: "txt",
                     symbol: "doc.plaintext", content: .empty, defaultOn: true),
        FileTemplate(id: "md", title: L10n.t("Markdown File", "Markdown 文件"), ext: "md",
                     symbol: "number.square", content: .empty, defaultOn: true),
        FileTemplate(id: "docx", title: L10n.t("Word Document", "Word 文档"), ext: "docx",
                     symbol: "doc.richtext", content: .bundled("blank.docx"), defaultOn: true),
        FileTemplate(id: "xlsx", title: L10n.t("Excel Workbook", "Excel 工作簿"), ext: "xlsx",
                     symbol: "tablecells", content: .bundled("blank.xlsx"), defaultOn: true),
        FileTemplate(id: "pptx", title: L10n.t("PowerPoint Presentation", "PowerPoint 演示文稿"), ext: "pptx",
                     symbol: "play.rectangle", content: .bundled("blank.pptx"), defaultOn: true),
        FileTemplate(id: "rtf", title: L10n.t("Rich Text Document", "富文本文档"), ext: "rtf",
                     symbol: "doc.text",
                     content: .text("{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Helvetica;}}\\f0\\fs24 }"), defaultOn: false),
        FileTemplate(id: "csv", title: L10n.t("CSV File", "CSV 文件"), ext: "csv",
                     symbol: "list.bullet.rectangle", content: .empty, defaultOn: false),
        FileTemplate(id: "json", title: L10n.t("JSON File", "JSON 文件"), ext: "json",
                     symbol: "curlybraces", content: .text("{\n}\n"), defaultOn: false),
        FileTemplate(id: "html", title: L10n.t("HTML File", "HTML 文件"), ext: "html",
                     symbol: "globe",
                     content: .text("<!DOCTYPE html>\n<html>\n<head>\n  <meta charset=\"utf-8\">\n  <title></title>\n</head>\n<body>\n\n</body>\n</html>\n"),
                     defaultOn: false),
        FileTemplate(id: "py", title: L10n.t("Python File", "Python 文件"), ext: "py",
                     symbol: "chevron.left.forwardslash.chevron.right", content: .empty, defaultOn: false),
        FileTemplate(id: "sh", title: L10n.t("Shell Script", "Shell 脚本"), ext: "sh",
                     symbol: "terminal", content: .text("#!/bin/bash\n"), defaultOn: false),
    ]

    static func builtIn(id: String) -> FileTemplate? { builtIn.first { $0.id == id } }

    /// Templates for the files in the user's templates folder, sorted by name.
    static func custom(in folder: URL) -> [FileTemplate] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.filter { !$0.hasPrefix(".") }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { name in
                let stem = (name as NSString).deletingPathExtension
                return FileTemplate(id: customPrefix + name, title: stem.isEmpty ? name : stem,
                                    ext: (name as NSString).pathExtension, symbol: "doc",
                                    content: .custom(name), defaultOn: true)
            }
    }

    /// Looks a template up by id. A custom id only resolves to a file that sits directly in `customFolder`.
    static func resolve(id: String, customFolder: URL) -> FileTemplate? {
        if let template = builtIn(id: id) { return template }
        guard id.hasPrefix(customPrefix) else { return nil }
        return custom(in: customFolder).first { $0.id == id }
    }
}
