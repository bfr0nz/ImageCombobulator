import Foundation
import ImageIO

@main struct Smoke {
    @MainActor static func main() async throws {
        let batch = Batch()
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let folder = URL(fileURLWithPath: CommandLine.arguments[2]).appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let bad = folder.appendingPathComponent("broken.arw")
        try Data("invalid".utf8).write(to: bad)
        let unsupported = folder.appendingPathComponent("skip.png")
        try Data().write(to: unsupported)
        batch.add([source, bad, source, unsupported], to: folder, options: Options())
        while batch.running { try await Task.sleep(for: .milliseconds(100)) }
        print(batch.status, batch.errors)
        precondition(batch.errors.count == 1 && batch.skipped == 1 && batch.progress == 1)
        for suffix in ["", " (2)"] {
            let url = folder.appendingPathComponent(source.deletingPathExtension().lastPathComponent + suffix + ".jpg")
            let file = CGImageSourceCreateWithURL(url as CFURL, nil)!
            let image = CGImageSourceCreateImageAtIndex(file, 0, nil)!
            let props = CGImageSourceCopyPropertiesAtIndex(file, 0, nil)! as NSDictionary
            print(url.path, image.width, image.height, image.colorSpace as Any)
            precondition(CGImageSourceGetType(file) as String? == "public.jpeg")
            precondition((props[kCGImagePropertyOrientation] as? Int ?? 1) == 1)
            precondition(image.width > 0 && image.height > 0)
        }

        let input = folder.appendingPathComponent("input", isDirectory: true)
        let output = folder.appendingPathComponent("converted", isDirectory: true)
        let nested = input.appendingPathComponent("nested", isDirectory: true)
        try FileManager.default.createDirectory(at: nested, withIntermediateDirectories: true)
        func runFolder() async {
            batch.add([input], to: output, options: Options())
            while batch.running { try? await Task.sleep(for: .milliseconds(50)) }
            print(batch.status, batch.skipped, "skipped")
        }
        try Data().write(to: nested.appendingPathComponent("nested.ARW"))
        try Data().write(to: input.appendingPathComponent(".hidden.ARW"))
        await runFolder()
        precondition(batch.queue.isEmpty && batch.skipped == 0 && batch.errors.isEmpty)
        for name in ["preview.jpg", "notes.txt", "clip.mov"] {
            try Data().write(to: input.appendingPathComponent(name))
        }
        await runFolder()
        precondition(batch.converted == 0 && batch.skipped == 3 && batch.errors.isEmpty)
        try FileManager.default.copyItem(at: source, to: input.appendingPathComponent("photo.ArW"))
        try FileManager.default.copyItem(at: bad, to: input.appendingPathComponent("broken.arw"))
        await runFolder()
        precondition(batch.converted == 1 && batch.errors.count == 1 && batch.skipped == 3)
        precondition(batch.done == 2 && batch.progress == 1)
        precondition(FileManager.default.fileExists(atPath: output.appendingPathComponent("photo.jpg").path))
    }
}
