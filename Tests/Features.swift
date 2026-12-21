import Foundation
import CoreImage
import ImageIO

@main struct Features {
    @MainActor static func main() async throws {
        let batch = Batch()
        let fm = FileManager.default
        let raw = URL(fileURLWithPath: CommandLine.arguments[1])
        let root = URL(fileURLWithPath: CommandLine.arguments[2]).appendingPathComponent(UUID().uuidString)
        let input = root.appendingPathComponent("input")
        let folder = input.appendingPathComponent("A/B")
        let output = input.appendingPathComponent("exports")
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        try fm.createDirectory(at: output, withIntermediateDirectories: true)
        let broken = folder.appendingPathComponent("b.arw")
        try fm.copyItem(at: raw, to: folder.appendingPathComponent("a.ARW"))
        try Data("bad".utf8).write(to: broken)
        try Data().write(to: input.appendingPathComponent("skip.txt"))
        try Data().write(to: output.appendingPathComponent("excluded.arw"))
        try fm.createSymbolicLink(at: input.appendingPathComponent("cycle"), withDestinationURL: input)
        func wait() async throws {
            for _ in 0..<3000 {
                if !batch.running { print(batch.status, batch.counts, batch.errors); return }
                try await Task.sleep(for: .milliseconds(50))
            }
            fatalError("timeout")
        }
        var options = Options()
        options.recursive = true
        options.skipExisting = true
        options.profile = .p3
        options.resolution = .hd
        options.prefix = "Test"
        options.sequence = true
        options.performance = .quiet
        batch.add([input], to: output, options: options)
        batch.togglePause()
        while batch.scanning { try await Task.sleep(for: .milliseconds(20)) }
        precondition(batch.paused && batch.active.isEmpty && batch.done == 0 && batch.queue.count == 2)
        batch.togglePause()
        try await wait()
        precondition(batch.converted == 1 && batch.canRetry && batch.skipped == 1)
        precondition(batch.originalBytes > 0 && batch.jpegBytes > 0)
        let img = output.appendingPathComponent("A/B/Test_0001.jpg")
        let first = try Data(contentsOf: img)
        let size = CIRAWFilter(imageURL: raw)!.outputImage!.extent.size
        func check(_ url: URL, _ options: Options) {
            let src = CGImageSourceCreateWithURL(url as CFURL, nil)!
            let jpeg = CGImageSourceCreateImageAtIndex(src,0,nil)!
            let props = CGImageSourceCopyPropertiesAtIndex(src,0,nil)! as NSDictionary
            let scale = options.resolution.scale(for: size, width: options.width, height: options.height)
            print(jpeg.width,jpeg.height,jpeg.colorSpace as Any,props[kCGImagePropertyProfileName] as Any)
            precondition(jpeg.width == Int((size.width*scale).rounded()) && jpeg.height == Int((size.height*scale).rounded()))
            precondition(jpeg.colorSpace?.name == options.profile.space.name)
            let exif = props[kCGImagePropertyExifDictionary] as? NSDictionary
            precondition((exif?["DateTimeOriginal"] != nil) == options.camera)
            precondition(props[kCGImagePropertyGPSDictionary] == nil)
        }
        check(img,options)
        try Data(contentsOf: raw).write(to: broken)
        let recovery = root.appendingPathComponent("recovery")
        batch.retry(to: recovery)
        try await wait()
        precondition(batch.converted == 1 && batch.errors.isEmpty)
        let recovered = recovery.appendingPathComponent("A/B/Test_0002.jpg")
        check(recovered, options)
        let originalTarget = output.appendingPathComponent("A/B/Test_0002.jpg")
        precondition(!fm.fileExists(atPath: originalTarget.path))
        try fm.copyItem(at: recovered, to: originalTarget)
        batch.add([input], to: output, options: options)
        try await wait()
        precondition(batch.existing == 2 && batch.skipped == 1 && batch.converted == 0)
        let current = try Data(contentsOf: img)
        precondition(current == first)
        options.profile = .adobe
        options.camera = false
        options.resolution = .custom
        options.width = 800
        options.height = 800
        options.date = true
        options.performance = .auto
        let engine = batch.converter
        guard case .saved(let file,_,_) = try engine.convert(Job(source: raw, folder: output, index: 7), options: options)
        else { fatalError() }
        print(file.lastPathComponent)
        check(file,options)
        options.resolution = .uhd
        options.profile = .srgb
        options.preserveFolders = false
        options.date = false
        batch.add([input], to: output, options: options)
        try await wait()
        check(output.appendingPathComponent("Test_0001.jpg"),options)
        precondition(batch.converted == 2)
        batch.add([raw,raw,raw], to: output, options: options)
        batch.togglePause()
        batch.cancel()
        try await wait()
        precondition(batch.canceled && batch.converted == 0)
        let meta: [AnyHashable: Any] = [kCGImagePropertyTIFFDictionary: ["Copyright":"A","Artist":"B","Model":"C"],
            kCGImagePropertyGPSDictionary: ["Latitude":12.0]]
        options.gps = true
        let tags = Converter.metadata(meta, options: options,width: 10,height: 20)
        precondition(tags[kCGImagePropertyGPSDictionary] != nil)
        precondition((tags[kCGImagePropertyTIFFDictionary] as? [String:String]) == ["Copyright":"A","Artist":"B"])
        options.skipExisting = false
        options.performance = .quiet
        options.resolution = .hd
        batch.add([raw, raw], to: output, options: options)
        while batch.scanning { try await Task.sleep(for: .milliseconds(10)) }
        batch.togglePause()
        while !batch.active.isEmpty { try await Task.sleep(for: .milliseconds(25)) }
        precondition(batch.paused && batch.done == 1 && batch.running)
        batch.add([raw], to: output, options: options)
        batch.togglePause()
        try await wait()
        precondition(batch.converted == 3 && batch.progress == 1)
        print("Passed")
    }
}
