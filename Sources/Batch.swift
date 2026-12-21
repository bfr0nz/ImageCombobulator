import SwiftUI
import ImageIO
import UserNotifications

private struct Scan {
    var jobs: [Job] = []
    var skipped = 0
    var errors: [String] = []

    mutating func collect(_ inputs: [URL], folder: URL, options: Options, offset: Int) {
        let manager = FileManager.default
        let destination = folder.resolvingSymlinksInPath().standardizedFileURL.path
        func sortedFiles(_ url: URL) throws -> [URL] {
            try manager.contentsOfDirectory(at: url, includingPropertiesForKeys:
                [.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.isPackageKey], options: .skipsHiddenFiles)
                .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
        }
        var stack = inputs.reversed().map { ($0, folder, true) }
        while let (url, output, root) = stack.popLast() {
            if Task.isCancelled { break }
            do {
                guard url.isFileURL else { skipped += 1; continue }
                let info = try url.resourceValues(forKeys: [.isDirectoryKey,.isRegularFileKey,.isSymbolicLinkKey,.isPackageKey])
                if info.isSymbolicLink == true { continue }
                if info.isDirectory == true {
                    if !root {
                        guard options.recursive, info.isPackage != true,
                              url.resolvingSymlinksInPath().standardizedFileURL.path != destination else { continue }
                    }
                    let next = !root && options.preserveFolders ? output.appendingPathComponent(url.lastPathComponent, isDirectory: true) : output
                    for child in try sortedFiles(url).reversed() { stack.append((child, next, false)) }
                } else if info.isRegularFile == true {
                    if CameraRAW.accepts(url) {
                        jobs.append(Job(source: url, folder: output, index: offset + jobs.count + 1))
                    } else { skipped += 1 }
                }
            } catch { errors.append("\(url.lastPathComponent) — \(error.localizedDescription)") }
        }
    }
}

@MainActor final class Batch: ObservableObject {
    let converter = Converter()
    private let pressure = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical], queue: .main)
    @Published private(set) var memoryLimited = false

    init() {
        pressure.setEventHandler { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.memoryLimited = !self.pressure.data.contains(.normal)
                self.tuner = ThroughputTuner()
                self.tuner.restart(at: self.elapsed)
                if !self.memoryLimited { self.pump() }
            }
        }
        pressure.resume()
    }

    private var tuner = ThroughputTuner()
    private(set) var pixelCount = 0
    private(set) var rates: [Double] = []
    var workerLimit: Int {
        if memoryLimited { return 1 }
        let mode = options.performance
        return mode == .fast ? min(tuner.target, mode.workers) : mode.workers
    }

    private var pending: [URL] = []
    private var scanTask: Task<Scan, Never>?
    private var next = 0
    private var sequence = 0
    private var failed: [Job] = []
    private var activity: NSObjectProtocol?
    private var start: TimeInterval?
    private var accrued: TimeInterval = 0
    private(set) var options = Options()
    @Published private(set) var queue: [Job] = []
    @Published private(set) var active: [Job] = []
    private var previewSource: URL?
    private var previewTask: Task<Void, Never>?
    @Published private(set) var errors: [String] = []
    @Published private(set) var running = false
    @Published private(set) var scanning = false
    @Published private(set) var stopping = false
    @Published private(set) var paused = false
    @Published private(set) var skipped = 0
    @Published private(set) var existing = 0
    @Published private(set) var converted = 0
    @Published private(set) var originalBytes: Int64 = 0
    @Published private(set) var jpegBytes: Int64 = 0
    @Published private(set) var outputFolder: URL?
    @Published var targeted = false
    @Published var showingErrors = false
    @Published var advanced = false
    @Published var thumbnail: CGImage?
    @Published var notificationIssue = false
    var done: Int { converted + existing + failed.count }
    var canRetry: Bool { !failed.isEmpty && !running }
    var progress: Double { Double(done) / Double(max(1, queue.count)) }
    var elapsed: TimeInterval { accrued + (start.map { ProcessInfo.processInfo.systemUptime - $0 } ?? 0) }
    var status: String {
        if stopping { return "Canceling…" }
        if paused { return active.isEmpty ? "Paused" : "Pausing after active photos…" }
        if scanning { return "Checking files…" }
        if running { return "Converting \(min(done+1,queue.count)) of \(queue.count)" }
        if outputFolder == nil { return "Ready to convert" }
        if done < queue.count || canceled { return "Conversion canceled" }
        if !errors.isEmpty { return "Finished with errors" }
        return queue.isEmpty ? "No RAW files found" : "Conversion complete"
    }
    private(set) var canceled = false
    var counts: String {
        "\(converted) converted   ·   \(skipped) unsupported   ·   \(existing) existing   ·   \(errors.count) failed"
    }
    var timing: String {
        let time = elapsed
        guard time > 0, converted > 0 else { return "Calculating speed…" }
        let rate = Double(converted) / time
        let remaining = time * Double(queue.count - done) / Double(max(1,done))
        return String(format: "%.2f photos/s", rate) + "   ·   ~" + Self.duration(remaining) + " left"
    }
    static func duration(_ seconds: Double) -> String {
        let n = Int(ceil(seconds))
        return n < 60 ? "\(n)s" : "\(n/60)m \(n%60)s"
    }

    func add(_ urls: [URL], to folder: URL, options: Options) {
        guard !stopping, !urls.isEmpty else { return }
        if !running {
            reset()
            outputFolder = folder
            self.options = options
            begin()
        }
        pending += urls
        pump()
    }

    func reset() {
        guard !running else { return }
        outputFolder = nil
        queue = []; errors = []; failed = []
        skipped = 0; existing = 0; converted = 0; sequence = 0
        originalBytes = 0; jpegBytes = 0; accrued = 0; canceled = false
        pixelCount = 0
        rates = []
        tuner = ThroughputTuner()
        thumbnail = nil
    }

    func retry(to folder: URL) {
        guard canRetry, let old = outputFolder else { return }
        let jobs = failed.map { job in
            let suffix = job.folder.pathComponents.dropFirst(old.pathComponents.count)
            return Job(source: job.source, folder: suffix.reduce(folder) { $0.appendingPathComponent($1) }, index: job.index)
        }
        let last = sequence
        reset()
        outputFolder = folder
        sequence = last
        queue = jobs
        begin()
        pump()
    }

    private func begin() {
        next = 0
        advanced = false
        running = true
        start = ProcessInfo.processInfo.systemUptime
        activity = ProcessInfo.processInfo.beginActivity(options: options.performance == .quiet ? .background : .userInitiated,
                                                          reason: "Converting photos")
    }

    private func freezeClock() {
        accrued = elapsed
        start = nil
    }

    func togglePause() {
        guard running, !stopping else { return }
        paused.toggle()
        if !paused && start == nil { start = ProcessInfo.processInfo.systemUptime }
        pump()
    }

    func cancel() {
        guard running else { return }
        canceled = true
        stopping = true
        paused = false
        pending = []
        scanTask?.cancel()
        pump()
    }

    private func pump() {
        guard running, !scanning else { return }
        if stopping {
            if active.isEmpty { finish() }
            return
        }
        if paused && (next < queue.count || !pending.isEmpty) {
            updatePreview()
            if active.isEmpty { freezeClock() }
            return
        }
        let settings = options
        let priority: TaskPriority = settings.performance == .quiet ? .utility : .userInitiated
        if !pending.isEmpty, let folder = outputFolder {
            let inputs = pending
            let offset = sequence
            pending = []
            scanning = true
            let scan = Task.detached(priority: priority) {
                var result = Scan()
                result.collect(inputs, folder: folder, options: settings, offset: offset)
                return result
            }
            scanTask = scan
            Task {
                let result = await scan.value
                scanTask = nil
                scanning = false
                tuner.restart(at: elapsed)
                sequence += result.jobs.count
                queue += result.jobs
                skipped += result.skipped
                errors += result.errors
                pump()
            }
            return
        }
        let limit = workerLimit
        while active.count < limit && next < queue.count {
            let job = queue[next]
            next += 1
            active.append(job)
            let engine = converter
            let work = Task.detached(priority: priority) { try engine.measuredExport(job, options: settings) }
            Task {
                do {
                    let export = try await work.value
                    switch export.result {
                    case .saved(_, let input, let output):
                        converted += 1
                        originalBytes += input
                        jpegBytes += output
                        pixelCount += export.pixels
                        let time = elapsed
                        rates.append(Double(converted) / max(time, 0.001))
                        if rates.count > 80 { rates.removeFirst() }
                        if settings.performance == .fast && !memoryLimited && !scanning && !paused {
                            tuner.record(pixels: export.pixels, at: time, ceiling: settings.performance.workers)
                        }
                    case .existing: existing += 1
                    }
                } catch {
                    failed.append(job)
                    errors.append("\(job.source.lastPathComponent) — \(error.localizedDescription)")
                }
                active.removeAll { $0.index == job.index }
                pump()
            }
        }
        if active.isEmpty { finish() }
        else { updatePreview() }
    }

    private func finish() {
        freezeClock()
        running = false
        paused = false
        stopping = false
        previewTask?.cancel()
        previewTask = nil
        previewSource = nil
        thumbnail = nil
        if let activity { ProcessInfo.processInfo.endActivity(activity) }
        activity = nil
        converter.releaseCaches()
        if options.notify && !canceled && Bundle.main.bundleIdentifier != nil && !NSApp.isActive {
            let content = UNMutableNotificationContent()
            content.title = status
            content.body = counts
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            Task {
                do { try await UNUserNotificationCenter.current().add(request) }
                catch { notificationIssue = true }
            }
        }
    }

    private func updatePreview() {
        guard let url = active.first?.source, url != previewSource else { return }
        previewSource = url
        previewTask?.cancel()
        thumbnail = nil
        previewTask = Task {
            // Avoid opening a second RAW stream for fast skips and failures.
            try? await Task.sleep(for: .milliseconds(65))
            guard !Task.isCancelled else { return }
            let image = await Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
                return CGImageSourceCreateThumbnailAtIndex(source, 0, [
                    kCGImageSourceCreateThumbnailWithTransform: true,
                    kCGImageSourceThumbnailMaxPixelSize: 180,
                    kCGImageSourceCreateThumbnailFromImageIfAbsent: false
                ] as CFDictionary)
            }.value
            if !Task.isCancelled && active.first?.source == url { thumbnail = image }
        }
    }
}
