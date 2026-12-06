import Foundation

// Tests for the shared code. Run with scripts/test.sh; argument 1 is Resources/Templates.

var failures = 0
func check(_ condition: @autoclosure () throws -> Bool, _ what: String, line: Int = #line) {
    let ok = (try? condition()) ?? false
    if !ok { failures += 1 }
    print(ok ? "  ok    \(what)" : "  FAIL  \(what) (line \(line))")
}

let fm = FileManager.default
let bundled = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let root = fm.temporaryDirectory.appendingPathComponent("rightclick-tests-\(UUID().uuidString)", isDirectory: true)
let folder = root.appendingPathComponent("target folder", isDirectory: true)
let custom = root.appendingPathComponent("Templates", isDirectory: true)
try fm.createDirectory(at: folder, withIntermediateDirectories: true)
try fm.createDirectory(at: custom, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: root) }

func create(_ id: String, in target: URL = folder) throws -> URL {
    guard let template = Catalog.resolve(id: id, customFolder: custom) else { throw FileCreator.Failure.templateMissing(id) }
    return try FileCreator.create(template, in: target, bundledFolder: bundled, customFolder: custom)
}

print("Naming")
check(FileCreator.fileName(base: "Untitled", ext: "txt", attempt: 1) == "Untitled.txt", "first name has no number")
check(FileCreator.fileName(base: "Untitled", ext: "txt", attempt: 2) == "Untitled 2.txt", "second name is numbered 2")
check(FileCreator.fileName(base: "Makefile", ext: "", attempt: 3) == "Makefile 3", "no dot without an extension")

print("Creating")
let base = L10n.untitled
let first = try create("txt")
check(first.lastPathComponent == "\(base).txt", "txt is created as \(base).txt")
check(try Data(contentsOf: first).isEmpty, "txt is empty")
try Data("keep me".utf8).write(to: first)
let second = try create("txt")
check(second.lastPathComponent == "\(base) 2.txt", "a taken name moves on to \(base) 2.txt")
check(try String(contentsOf: first, encoding: .utf8) == "keep me", "the existing file is not overwritten")
try fm.createDirectory(at: folder.appendingPathComponent("\(base).md"), withIntermediateDirectories: false)
check(try create("md").lastPathComponent == "\(base) 2.md", "a folder with the same name is skipped too")

print("Built-in types")
for template in Catalog.builtIn {
    let url = try create(template.id)
    let data = try Data(contentsOf: url)
    check(url.pathExtension == template.ext, "\(template.id): extension is .\(template.ext)")
    switch template.content {
    case .empty: check(data.isEmpty, "\(template.id): empty")
    case .text(let text): check(data == Data(text.utf8), "\(template.id): has its starter text")
    case .bundled(let name):
        check(data == (try Data(contentsOf: bundled.appendingPathComponent(name))), "\(template.id): is a copy of \(name)")
        check(data.prefix(2) == Data("PK".utf8), "\(template.id): is a zip package")
    case .custom: break
    }
}
let script = folder.appendingPathComponent("\(base).sh")
check((try fm.attributesOfItem(atPath: script.path)[.posixPermissions] as? Int) == 0o755, "sh: is executable")
check(Catalog.builtIn.filter(\.defaultOn).map(\.id) == ["txt", "md", "docx", "xlsx", "pptx"], "default menu is txt, md, docx, xlsx, pptx")
check(Set(Catalog.builtIn.map(\.id)).count == Catalog.builtIn.count, "type ids are unique")

print("Custom templates")
try Data("# Notes\n".utf8).write(to: custom.appendingPathComponent("Meeting Notes.md"))
try Data().write(to: custom.appendingPathComponent(".DS_Store"))
let customs = Catalog.custom(in: custom)
check(customs.map(\.id) == ["custom:Meeting Notes.md"], "lists files, skips hidden ones")
check(customs.first?.title == "Meeting Notes", "title is the file name without extension")
let note = try create("custom:Meeting Notes.md")
check(note.lastPathComponent == "Meeting Notes.md", "new file keeps the template's name")
check(try String(contentsOf: note, encoding: .utf8) == "# Notes\n", "new file has the template's contents")
check(try create("custom:Meeting Notes.md").lastPathComponent == "Meeting Notes 2.md", "second copy is numbered")

print("Refusals")
check(Catalog.resolve(id: "custom:../target folder/\(base).txt", customFolder: custom) == nil, "a custom id cannot point outside the templates folder")
check(Catalog.resolve(id: "exe", customFolder: custom) == nil, "unknown ids resolve to nothing")
check((try? create("txt", in: root.appendingPathComponent("missing"))) == nil, "a missing folder is an error")
check((try? create("txt", in: first)) == nil, "a file given as the folder is an error")
check(!fm.fileExists(atPath: root.appendingPathComponent("missing").path), "the missing folder is not created")

print(failures == 0 ? "\nAll tests passed." : "\n\(failures) test(s) failed.")
exit(failures == 0 ? 0 : 1)
