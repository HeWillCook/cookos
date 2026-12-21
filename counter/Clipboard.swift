import AppKit

// Tests use a separate pasteboard and never touch the user's general clipboard.
let env = ProcessInfo.processInfo.environment
let board = env["COOK_TEST_PASTEBOARD"].map {
    NSPasteboard(name: .init("local.cookos.test." + $0))
} ?? .general
let files = FileManager.default

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

func paste() throws {
    let folder = URL(fileURLWithPath: files.currentDirectoryPath, isDirectory: true)
    let sources = board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
    if sources.isEmpty {
        // An image from a screenshot has no file URL. Never treat clipboard text as a path.
        guard let pixels = board.data(forType: .png) ?? board.data(forType: .tiff),
              let image = NSBitmapImageRep(data: pixels),
              let png = image.representation(using: .png, properties: [:]) else {
            fail("Copy files or an image on the Mac first")
        }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let output = folder.appendingPathComponent("Clipboard-\(stamp).png")
        try png.write(to: output, options: .withoutOverwriting)
        print("Saved \(output.lastPathComponent)")
        return
    }
    var targets = Set<URL>()
    let jobs = sources.map { source -> (URL, URL) in
        let output = folder.appendingPathComponent(source.lastPathComponent)
        guard targets.insert(output).inserted, !files.fileExists(atPath: output.path) else {
            fail("Name already in use. Nothing pasted.")
        }
        let original = source.resolvingSymlinksInPath().standardizedFileURL.pathComponents
        guard !folder.resolvingSymlinksInPath().standardizedFileURL.pathComponents.starts(with: original) else {
            fail("Cannot paste a folder inside itself")
        }
        return (source, output)
    }
    var copied = 0
    for (source, output) in jobs {
        do { try files.copyItem(at: source, to: output) }
        catch { fail("Copied \(copied) of \(jobs.count). " + error.localizedDescription) }
        copied += 1
    }
    print("Pasted \(copied) item(s)")
}

let paths = CommandLine.arguments.dropFirst(2).map { URL(fileURLWithPath: $0).absoluteURL }
switch CommandLine.arguments.dropFirst().first {
case "copy":
    guard !paths.isEmpty, paths.allSatisfy({ files.fileExists(atPath: $0.path) }) else { fail("Select local files first") }
    board.clearContents()
    guard board.writeObjects(paths as [NSURL]) else { fail("Could not copy files") }
    print("Copied \(paths.count) item(s) to macOS")
case "image":
    guard paths.count == 1, let image = NSImage(contentsOf: paths[0]), let data = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: data), let png = bitmap.representation(using: .png, properties: [:]) else {
        fail("Select one image")
    }
    board.clearContents()
    guard board.setData(png, forType: .png) else { fail("Could not copy image") }
    print("Copied image to macOS")
case "paste":
    do { try paste() } catch { fail(error.localizedDescription) }
default:
    fail("Usage: cook clipboard copy FILE... | image FILE | paste")
}
