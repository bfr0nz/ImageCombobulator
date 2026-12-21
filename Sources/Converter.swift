import CoreImage
import ImageIO
import Metal
import UniformTypeIdentifiers

enum CameraRAW {
    static func accepts(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return ext == "arw" || UTType(filenameExtension: ext)?.conforms(to: .rawImage) == true
    }
}

struct RenderedPhoto: @unchecked Sendable {
    let pixels: CGImage
    let properties: [AnyHashable: Any]

    func jpeg(_ options: Options) throws -> Data {
        let data = NSMutableData()
        guard let writer = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw PhotoError.jpeg }
        let tags = Converter.metadata(properties, options: options, width: pixels.width, height: pixels.height)
        CGImageDestinationAddImage(writer, pixels, tags as CFDictionary)
        guard CGImageDestinationFinalize(writer) else { throw PhotoError.jpeg }
        return data as Data
    }
}

enum PhotoError: String, LocalizedError {
    case input = "Select a camera RAW file supported by macOS."
    case raw = "macOS couldn’t decode this RAW. Check the file and camera support."
    case render = "Unable to render the image."
    case jpeg = "Unable to encode the JPEG."
    var errorDescription: String? { rawValue }
}

// CIContext can be shared across threads. Each job owns its mutable filters and encoder.
final class Converter: @unchecked Sendable {
    private let context: CIContext
    let device: String
    init() {
        let options: [CIContextOption: Any] = [.cacheIntermediates: false, .workingFormat: CIFormat.RGBAh]
        if let gpu = MTLCreateSystemDefaultDevice() {
            context = CIContext(mtlDevice: gpu, options: options)
            device = "Metal · " + gpu.name
        } else {
            context = CIContext(options: options)
            device = "Core Image"
        }
    }

    func releaseCaches() { context.clearCaches() }

    func convert(_ job: Job, options: Options) throws -> ExportResult {
        try measuredExport(job, options: options).result
    }

    func measuredExport(_ job: Job, options: Options) throws -> (result: ExportResult, pixels: Int) {
        try autoreleasepool {
            let source = job.source
            guard CameraRAW.accepts(source) else { throw PhotoError.input }
            let manager = FileManager.default
            func existing(_ stem: String) -> Bool {
                ["jpg", "jpeg", "JPG", "JPEG"].contains {
                    manager.fileExists(atPath: job.folder.appendingPathComponent(stem + "." + $0).path)
                }
            }
            // Only date-based names need the RAW's capture metadata before checking for duplicates.
            let simpleName = options.date ? nil : options.stem(for: source, index: job.index, capture: nil)
            if options.skipExisting, let simpleName, existing(simpleName) { return (.existing, 0) }
            guard manager.isReadableFile(atPath: source.path) else { throw CocoaError(.fileReadNoPermission) }
            guard let raw = CIRAWFilter(imageURL: source) else { throw PhotoError.raw }
            let properties = raw.properties
            let exif = properties[kCGImagePropertyExifDictionary] as? [String: Any]
            let stem = simpleName ?? options.stem(for: source, index: job.index, capture: exif?["DateTimeOriginal"] as? String)
            if options.skipExisting && options.date && existing(stem) { return (.existing, 0) }
            let target = job.folder.appendingPathComponent(stem + ".jpg")

            let photo = try render(raw, options: options)
            let data = try photo.jpeg(options)
            try manager.createDirectory(at: job.folder, withIntermediateDirectories: true)
            var url = target
            var number = 1
            while true {
                do {
                    try data.write(to: url, options: .withoutOverwriting)
                    let bytes = (try? source.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                    return (.saved(url, Int64(bytes), Int64(data.count)), photo.pixels.width * photo.pixels.height)
                } catch CocoaError.fileWriteFileExists {
                    if options.skipExisting { return (.existing, 0) }
                    number += 1
                    url = job.folder.appendingPathComponent("\(stem) (\(number)).jpg")
                }
            }
        }
    }

    func preview(_ url: URL, options: Options) throws -> RenderedPhoto {
        try autoreleasepool {
            guard CameraRAW.accepts(url), let raw = CIRAWFilter(imageURL: url) else { throw PhotoError.raw }
            return try render(raw, options: options)
        }
    }

    private func render(_ raw: CIRAWFilter, options: Options) throws -> RenderedPhoto {
        raw.isDraftModeEnabled = false
        raw.scaleFactor = 1
        guard var image = raw.outputImage else { throw PhotoError.raw }
        let scale = options.resolution.scale(for: image.extent.size, width: options.width, height: options.height)
        if scale < 1 {
            let size = image.extent.size
            image = image.applyingFilter("CILanczosScaleTransform", parameters: [
                kCIInputScaleKey: scale, kCIInputAspectRatioKey: 1
            ]).cropped(to: CGRect(x: 0, y: 0, width: max(1,(size.width * scale).rounded()),
                                 height: max(1,(size.height * scale).rounded())))
        }
        guard let pixels = context.createCGImage(image, from: image.extent, format: .RGBA8,
                                                  colorSpace: options.profile.space) else { throw PhotoError.render }
        return RenderedPhoto(pixels: pixels, properties: raw.properties)
    }

    static func metadata(_ source: [AnyHashable: Any], options: Options, width: Int, height: Int) -> [CFString: Any] {
        var tags: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: Double(options.quality) / 100,
            kCGImagePropertyOrientation: 1
        ]
        var keys: Set<String> = []
        if options.camera {
            keys.formUnion(["Make","Model","DateTime"])
            var exif = source[kCGImagePropertyExifDictionary] as? [String: Any] ?? [:]
            exif["PixelXDimension"] = width
            exif["PixelYDimension"] = height
            exif["ColorSpace"] = options.profile == .srgb ? 1 : 65535
            tags[kCGImagePropertyExifDictionary] = exif
            tags[kCGImagePropertyExifAuxDictionary] = source[kCGImagePropertyExifAuxDictionary]
        }
        if options.copyright {
            keys.formUnion(["Artist","Copyright"])
            if let iptc = source[kCGImagePropertyIPTCDictionary] as? [String: Any] {
                tags[kCGImagePropertyIPTCDictionary] = iptc.filter { ["CopyrightNotice","Byline","Credit","Source"].contains($0.key) }
            }
        }
        if let tiff = source[kCGImagePropertyTIFFDictionary] as? [String: Any] {
            tags[kCGImagePropertyTIFFDictionary] = tiff.filter { keys.contains($0.key) }
        }
        if options.gps { tags[kCGImagePropertyGPSDictionary] = source[kCGImagePropertyGPSDictionary] }
        return tags
    }
}
