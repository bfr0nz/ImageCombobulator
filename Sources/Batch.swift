import SwiftUI

@MainActor final class Batch: ObservableObject {
    private let converter = Converter()
    @Published var queue: [URL] = []
    @Published var done = 0
    @Published var errors: [String] = []
    @Published var running = false
    @Published var stopping = false
    @Published var skipped = 0
    @Published var targeted = false
    @Published var showingErrors = false
    var outputFolder: URL?
    var progress: Double { Double(done) / Double(max(1, queue.count)) }
    var status: String {
        if stopping { return "Finishing current photo…" }
        if running { return "Converting \(min(done + 1, queue.count)) of \(queue.count) photos" }
        if queue.isEmpty { return "Ready to convert" }
        let count = done - errors.count
        return "\(count) JPEG\(count == 1 ? "" : "s") saved" +
            (errors.isEmpty ? "" : " · \(errors.count) failed") +
            (done < queue.count ? " · \(queue.count - done) canceled" : "")
    }

    func add(_ urls: [URL], to folder: URL, quality: Int) {
        guard !stopping else { return }
        let photos = urls.filter { $0.isFileURL && $0.pathExtension.lowercased() == "arw" }
        if !running {
            done = 0
            queue = []
            errors = []
            skipped = 0
        }
        skipped += urls.count - photos.count
        queue += photos
        guard !running, !queue.isEmpty else { return }
        running = true
        outputFolder = folder
        Task {
            let activity = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Converting photos")
            defer { ProcessInfo.processInfo.endActivity(activity) }
            while done < queue.count && !stopping {
                let file = queue[done]
                do {
                    _ = try await converter.convert(file, into: folder, quality: quality)
                } catch {
                    errors.append("\(file.lastPathComponent) — \(error.localizedDescription)")
                }
                done += 1
            }
            running = false
            stopping = false
        }
    }
}
