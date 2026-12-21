import Foundation
import ImageIO

// Use the landscape Sony a6700 sample linked in the benchmark notes.
// LibRaw is a test-only dependency. The app never links to it.
@main struct CompareLibRaw {
    static let width = 6192, height = 4128

    static func cpu(_ url: URL, target: URL) throws {
        let raw = libraw_init(0)!
        defer { libraw_close(raw) }
        precondition(libraw_open_file(raw, url.path) == 0)
        precondition(libraw_unpack(raw) == 0)
        precondition(libraw_dcraw_process(raw) == 0)
        var error: Int32 = 0
        let buffer = libraw_dcraw_make_mem_image(raw, &error)!
        defer { libraw_dcraw_clear_mem(buffer) }
        let w = Int(buffer.pointee.width), h = Int(buffer.pointee.height)
        precondition(error == 0 && buffer.pointee.bits == 8 && buffer.pointee.colors == 3)
        precondition(w >= width && h >= height && Int(buffer.pointee.data_size) == w*h*3)
        try withUnsafePointer(to: &buffer.pointee.data) { data in
            let provider = CGDataProvider(dataInfo: nil, data: data, size: w*h*3, releaseData: { _,_,_ in })!
            let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 24, bytesPerRow: w*3,
                                space: Profile.srgb.space, bitmapInfo: [], provider: provider, decode: nil,
                                shouldInterpolate: false, intent: .defaultIntent)!
            let cropped = image.cropping(to: CGRect(x: (w-width)/2, y: (h-height)/2, width: width, height: height))!
            let photo = RenderedPhoto(pixels: cropped, properties: [:])
            try photo.jpeg(Options()).write(to: target, options: .withoutOverwriting)
        }
    }

    static func main() throws {
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let engine = Converter()
        print(engine.device, String(cString: libraw_version()))
        precondition(engine.device.hasPrefix("Metal"))
        let fm = FileManager.default
        for round in 0...5 {
            for useCPU in [round.isMultiple(of: 2), !round.isMultiple(of: 2)] {
                let folder = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
                try fm.createDirectory(at: folder, withIntermediateDirectories: false)
                defer { try? fm.removeItem(at: folder) }
                let count = round == 0 ? 2 : 6
                let urls = (1...count).map { folder.appendingPathComponent(String(format: "%04d.jpg", $0)) }
                var settings = Options()
                settings.sequence = true
                let options = settings
                let start = ProcessInfo.processInfo.systemUptime
                DispatchQueue.concurrentPerform(iterations: 2) { worker in
                    for i in stride(from: worker, to: count, by: 2) {
                        autoreleasepool {
                            if useCPU { try! cpu(source, target: urls[i]) }
                            else {
                                let job = Job(source: source, folder: folder, index: i+1)
                                _ = try! engine.convert(job, options: options)
                            }
                        }
                    }
                }
                let seconds = ProcessInfo.processInfo.systemUptime - start
                for url in urls {
                    try autoreleasepool {
                        let data = try Data(contentsOf: url)
                        let src = CGImageSourceCreateWithData(data as CFData, nil)!
                        let image = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)!
                        precondition(image.width == width && image.height == height && image.colorSpace?.name == Profile.srgb.space.name)
                        precondition(CGImageSourceGetStatusAtIndex(src, 0) == .statusComplete)
                    }
                }
                print(round, useCPU ? "LibRaw" : "Metal", seconds)
                fflush(stdout)
            }
        }
    }
}
