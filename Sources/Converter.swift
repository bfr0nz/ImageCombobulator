import CoreImage
import ImageIO
import UniformTypeIdentifiers

enum PhotoError: String, LocalizedError {
    case input = "Select a Sony .ARW file."
    case raw = "macOS couldn’t decode this RAW. Check the file and camera support."
    case render = "Unable to render the full-size image."
    case jpeg = "Unable to encode the JPEG."
    var errorDescription: String? { rawValue }
}

actor Converter {
    private let context = CIContext(options: [.cacheIntermediates: false,
                                               .workingFormat: CIFormat.RGBAh])
    private let rgb = CGColorSpace(name: CGColorSpace.sRGB)!

    func convert(_ source: URL, into folder: URL, quality: Int) throws -> URL {
        try autoreleasepool {
            guard source.pathExtension.lowercased() == "arw" else { throw PhotoError.input }
            guard FileManager.default.isReadableFile(atPath: source.path) else {
                throw CocoaError(.fileReadNoPermission)
            }
            guard let raw = CIRAWFilter(imageURL: source) else { throw PhotoError.raw }
            raw.isDraftModeEnabled = false
            raw.scaleFactor = 1
            guard let image = raw.outputImage,
                  let pixels = context.createCGImage(image, from: image.extent,
                                                      format: .RGBA8, colorSpace: rgb) else {
                throw PhotoError.render
            }
            let data = NSMutableData()
            guard let writer = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw PhotoError.jpeg }
            // RAW rendering has already rotated the pixels into display orientation.
            var options: [CFString: Any] = [
                kCGImageDestinationLossyCompressionQuality: Double(quality) / 100,
                kCGImagePropertyOrientation: 1
            ]
            if var exif = raw.properties[kCGImagePropertyExifDictionary] as? [String: Any] {
                exif[kCGImagePropertyExifPixelXDimension as String] = pixels.width
                exif[kCGImagePropertyExifPixelYDimension as String] = pixels.height
                exif[kCGImagePropertyExifColorSpace as String] = 1
                options[kCGImagePropertyExifDictionary] = exif
            }
            if let tiff = raw.properties[kCGImagePropertyTIFFDictionary] as? [String: Any] {
                let keys = [kCGImagePropertyTIFFMake, kCGImagePropertyTIFFModel, kCGImagePropertyTIFFDateTime] as [String]
                options[kCGImagePropertyTIFFDictionary] = tiff.filter { keys.contains($0.key) }
            }
            CGImageDestinationAddImage(writer, pixels, options as CFDictionary)
            guard CGImageDestinationFinalize(writer) else { throw PhotoError.jpeg }
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let stem = source.deletingPathExtension().lastPathComponent
            var index = 1
            while true {
                let name = index == 1 ? stem : "\(stem) (\(index))"
                let url = folder.appendingPathComponent(name + ".jpg")
                do {
                    try (data as Data).write(to: url, options: .withoutOverwriting)
                    return url
                } catch CocoaError.fileWriteFileExists {
                    index += 1
                }
            }
        }
    }
}
