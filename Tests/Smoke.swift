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
        batch.add([source, bad, source, folder.appendingPathComponent("skip.png")], to: folder, quality: 98)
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
    }
}
