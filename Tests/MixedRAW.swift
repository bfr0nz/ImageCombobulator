import Foundation
import ImageIO

@main struct MixedRAW {
    @MainActor static func main() async throws {
        let files = CommandLine.arguments.dropFirst().map { URL(fileURLWithPath: $0) }
        precondition(files.count > 1)
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? fm.removeItem(at: root) }
        let batch = Batch()
        var options = Options()
        options.sequence = true
        options.performance = .fast
        func run(_ inputs: [URL]) async throws {
            batch.add(inputs, to: root, options: options)
            while batch.running { try await Task.sleep(for: .milliseconds(25)) }
            print(batch.counts, batch.errors)
        }
        try await run(files)
        var total = 0
        for (index, file) in files.enumerated() {
            let jpegURL = root.appendingPathComponent(String(format: "%04d.jpg", index+1))
            guard let source = CGImageSourceCreateWithURL(jpegURL as CFURL, nil) else { continue }
            let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
            let tags = CGImageSourceCopyPropertiesAtIndex(source, 0, nil)! as NSDictionary
            print(file.lastPathComponent, image.width, image.height, tags[kCGImagePropertyProfileName] ?? "-")
            precondition(CGImageSourceGetStatusAtIndex(source, 0) == .statusComplete)
            precondition(tags[kCGImagePropertyGPSDictionary] == nil)
            precondition(image.colorSpace?.name == options.profile.space.name)
            precondition(image.width > 0 && image.height > 0)
            total += image.width * image.height
        }
        precondition(batch.converted == files.count && batch.pixelCount == total)
        options.skipExisting = true
        try await run(files)
        precondition(batch.existing == files.count && batch.converted == 0 && batch.errors.isEmpty)
        print("Passed")
    }
}
