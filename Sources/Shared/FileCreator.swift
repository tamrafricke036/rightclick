import Foundation

enum FileCreator {
    enum Failure: LocalizedError {
        case folderMissing(String)
        case templateMissing(String)
        case noFreeName(String)

        var errorDescription: String? {
            switch self {
            case .folderMissing(let path):
                return L10n.t("The folder “\(path)” does not exist.", "文件夹“\(path)”不存在。")
            case .templateMissing(let name):
                return L10n.t("The template “\(name)” could not be found.", "找不到模板“\(name)”。")
            case .noFreeName(let name):
                return L10n.t("Could not find a free name for “\(name)”.", "无法为“\(name)”找到可用的文件名。")
            }
        }
    }

    /// `Untitled.txt`, then `Untitled 2.txt`, `Untitled 3.txt`, …
    static func fileName(base: String, ext: String, attempt: Int) -> String {
        let stem = attempt <= 1 ? base : "\(base) \(attempt)"
        return ext.isEmpty ? stem : "\(stem).\(ext)"
    }

    /// Creates a new file from `template` in `folder` and returns its URL. Never overwrites:
    /// the write itself is exclusive, so a file that appears in the meantime is skipped too.
    static func create(_ template: FileTemplate, in folder: URL, bundledFolder: URL, customFolder: URL) throws -> URL {
        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw Failure.folderMissing(folder.path)
        }

        var source: URL?
        switch template.content {
        case .bundled(let name): source = bundledFolder.appendingPathComponent(name)
        case .custom(let name): source = customFolder.appendingPathComponent(name)
        case .empty, .text: break
        }
        if let source, !fm.fileExists(atPath: source.path) {
            throw Failure.templateMissing(source.lastPathComponent)
        }

        for attempt in 1...9999 {
            let url = folder.appendingPathComponent(fileName(base: template.baseName, ext: template.ext, attempt: attempt))
            if fm.fileExists(atPath: url.path) { continue }
            do {
                if let source {
                    try fm.copyItem(at: source, to: url)
                    // A copy keeps the template's dates; a new file should look new.
                    let now = Date()
                    try? fm.setAttributes([.creationDate: now, .modificationDate: now], ofItemAtPath: url.path)
                } else {
                    var data = Data()
                    if case .text(let text) = template.content { data = Data(text.utf8) }
                    try data.write(to: url, options: .withoutOverwriting)
                    if template.ext == "sh" {
                        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
                    }
                }
                return url
            } catch let error as CocoaError where error.code == .fileWriteFileExists {
                continue
            }
        }
        throw Failure.noFreeName(fileName(base: template.baseName, ext: template.ext, attempt: 1))
    }
}
