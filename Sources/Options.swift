import CoreGraphics
import Foundation

enum Resolution: String, CaseIterable, Codable {
    case original = "Original (recommended)"
    case uhd = "4K · 3840 × 2160"
    case hd = "1080p · 1920 × 1080"
    case custom = "Custom bounds"

    func scale(for size: CGSize, width: Int, height: Int) -> CGFloat {
        let bounds: (Int, Int)
        switch self {
        case .original: return 1
        case .uhd: bounds = size.width >= size.height ? (3840,2160) : (2160,3840)
        case .hd: bounds = size.width >= size.height ? (1920,1080) : (1080,1920)
        case .custom: bounds = (width,height)
        }
        return min(1, CGFloat(max(1,bounds.0)) / size.width, CGFloat(max(1,bounds.1)) / size.height)
    }
}

enum Profile: String, CaseIterable, Codable {
    case srgb = "sRGB", p3 = "Display P3", adobe = "Adobe RGB (1998)"
    var space: CGColorSpace {
        switch self {
        case .srgb: return CGColorSpace(name: CGColorSpace.sRGB)!
        case .p3: return CGColorSpace(name: CGColorSpace.displayP3)!
        case .adobe: return CGColorSpace(name: CGColorSpace.adobeRGB1998)!
        }
    }
}

enum Performance: String, CaseIterable, Codable {
    case auto = "Automatic", fast = "Performance", quiet = "Background"
    var workers: Int {
        let system = ProcessInfo.processInfo
        let budget = min(system.activeProcessorCount / 3, Int(system.physicalMemory >> 30) / 6)
        switch self {
        case .quiet: return 1
        case .auto: return system.isLowPowerModeEnabled ? 1 : max(1,min(2,budget))
        case .fast: return max(1, budget)
        }
    }
}

struct Options: Codable {
    var quality = 98
    var resolution = Resolution.original
    var width = 2048
    var height = 2048
    var profile = Profile.srgb
    var recursive = false
    var preserveFolders = true
    var skipExisting = false
    var camera = true
    var copyright = true
    var gps = false
    var prefix = ""
    var date = false
    var sequence = false
    var performance = Performance.auto
    var notify = false

    func stem(for file: URL, index: Int, capture: String?) -> String {
        var parts: [String] = []
        let clean = prefix.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
            .components(separatedBy: CharacterSet(charactersIn: "/:\0")).joined(separator: "-")
        if !clean.isEmpty { parts.append(String(clean.prefix(64))) }
        if date {
            let digits = String((capture ?? "").prefix(10).filter { $0.isNumber })
            if digits.count == 8 {
                parts.append(digits)
            } else if let created = try? file.resourceValues(forKeys: [.creationDateKey]).creationDate {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_US_POSIX")
                formatter.dateFormat = "yyyyMMdd"
                parts.append(formatter.string(from: created))
            }
        }
        parts.append(sequence ? String(format: "%04d", index) : file.deletingPathExtension().lastPathComponent)
        return parts.joined(separator: "_")
    }
}

struct Job: Sendable {
    let source: URL
    let folder: URL
    let index: Int
}

enum ExportResult {
    case saved(URL, Int64, Int64)
    case existing
}

// Compare sustained output, never a single file's latency. Start conservatively
// and back off when another worker does not pay for itself.
struct ThroughputTuner {
    private(set) var target = 2
    private var start = 0.0
    private var count = 0
    private var total = 0
    private var previous: Double?
    private var settled = false

    mutating func restart(at time: Double) {
        start = time
        count = 0
        total = 0
    }

    mutating func record(pixels: Int, at time: Double, ceiling: Int) {
        guard !settled, pixels > 0, ceiling > 2 else { return }
        total += pixels
        count += 1
        guard count >= 2 * target, time > start else { return }
        let rate = Double(total) / (time - start)
        if let previous, rate < previous * 1.03 {
            target -= 1
            settled = true
        } else if target < ceiling {
            target += 1
        } else {
            settled = true
        }
        previous = rate
        restart(at: time)
    }
}
