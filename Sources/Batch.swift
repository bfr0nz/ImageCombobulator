import SwiftUI

private actor InputScanner {
    struct Result {
        var photos: [URL] = []
        var skipped = 0
        var errors: [String] = []

        mutating func include(_ file: URL) {
            if file.isFileURL && file.pathExtension.lowercased() == "arw" {
                photos.append(file)
            } else {
                skipped += 1
            }
        }
    }

    func scan(_ inputs: [URL]) -> Result {
        var result = Result()
        let manager = FileManager.default
        for input in inputs {
            var directory: ObjCBool = false
            guard input.isFileURL, input.hasDirectoryPath || (manager.fileExists(atPath: input.path, isDirectory: &directory) &&
                  directory.boolValue) else {
                result.include(input)
                continue
            }
            do {
                let files = try manager.contentsOfDirectory(at: input,
                    includingPropertiesForKeys: [.isRegularFileKey], options: .skipsHiddenFiles)
                for file in files.sorted(by: { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }) {
                    do {
                        if try file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true {
                            result.include(file)
                        }
                    } catch {
                        result.errors.append("\(file.lastPathComponent) — \(error.localizedDescription)")
                    }
                }
            } catch {
                result.errors.append("\(input.lastPathComponent) — \(error.localizedDescription)")
            }
        }
        return result
    }
}

@MainActor final class Batch: ObservableObject {
    private let converter = Converter()
    private let scanner = InputScanner()
    private var pending: [URL] = []
    @Published var queue: [URL] = []
    @Published var done = 0
    @Published var errors: [String] = []
    @Published var running = false
    @Published var scanning = false
    @Published var stopping = false
    @Published var skipped = 0
    @Published var targeted = false
    @Published var showingErrors = false
    @Published var converted = 0
    var outputFolder: URL?
    var progress: Double { Double(done) / Double(max(1, queue.count)) }
    var status: String {
        if stopping { return scanning ? "Stopping scan…" : "Finishing current photo…" }
        if scanning { return "Checking files…" }
        if running { return "Converting \(min(done + 1, queue.count)) of \(queue.count) photos" }
        if outputFolder == nil { return "Ready to convert" }
        return "\(converted) converted" +
            (errors.isEmpty ? "" : " · \(errors.count) failed") +
            (done < queue.count ? " · \(queue.count - done) canceled" : "")
    }

    func add(_ urls: [URL], to folder: URL, quality: Int) {
        guard !stopping, !urls.isEmpty else { return }
        pending += urls
        guard !running else { return }
        done = 0
        converted = 0
        queue = []
        errors = []
        skipped = 0
        running = true
        scanning = true
        outputFolder = folder
        Task {
            let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Converting photos")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            while !stopping {
                if !pending.isEmpty {
                    scanning = true
                    let inputs = pending
                    pending = []
                    let result = await scanner.scan(inputs)
                    queue += result.photos
                    skipped += result.skipped
                    errors += result.errors
                    scanning = false
                    continue
                }
                guard done < queue.count else { break }
                let file = queue[done]
                do {
                    _ = try await converter.convert(file, into: folder, quality: quality)
                    converted += 1
                } catch {
                    errors.append("\(file.lastPathComponent) — \(error.localizedDescription)")
                }
                done += 1
            }
            pending = []
            scanning = false
            running = false
            stopping = false
        }
    }
}
