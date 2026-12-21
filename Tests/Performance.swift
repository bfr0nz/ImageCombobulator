import Foundation
import ImageIO

@main struct PerformanceTests {
    @MainActor static func main() async throws {
        let sony = URL(fileURLWithPath: CommandLine.arguments[1])
        let second = URL(fileURLWithPath: CommandLine.arguments[2])
        for ext in ["ARW", "arw", "NEF", "CR2", "DNG", "RAF", "ORF", "RW2"] {
            precondition(CameraRAW.accepts(URL(fileURLWithPath: "photo." + ext)), ext)
        }
        for ext in ["png", "jpg", "txt", "mov", "unknown", ""] {
            precondition(!CameraRAW.accepts(URL(fileURLWithPath: "photo." + ext)), ext)
        }
        var tuner = ThroughputTuner()
        var t = 0.0
        for n in 2...5 {
            for _ in 0..<(2 * n) {
                t += 1 / Double(n)
                tuner.record(pixels: 1000, at: t, ceiling: 8)
            }
            precondition(tuner.target == n + 1)
        }
        for _ in 0..<12 {
            t += 1
            tuner.record(pixels: 1000, at: t, ceiling: 8)
        }
        precondition(tuner.target == 5)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let batch = Batch()
        var options = Options()
        options.performance = .fast
        options.sequence = true
        batch.add([sony, second], to: root, options: options)
        while batch.running { try await Task.sleep(for: .milliseconds(50)) }
        print(batch.counts, batch.errors)
        precondition(batch.converted == 2 && batch.pixelCount > 0 && batch.rates.count == 2)
        for (i, url) in [sony, second].enumerated() {
            let preview = try batch.converter.preview(url, options: options)
            let data = try preview.jpeg(options)
            let exported = try Data(contentsOf: root.appendingPathComponent("000\(i+1).jpg"))
            let image = CGImageSourceCreateImageAtIndex(CGImageSourceCreateWithData(exported as CFData, nil)!, 0, nil)!
            precondition(image.width == preview.pixels.width && image.height == preview.pixels.height)
            print(url.pathExtension, image.width, image.height, "Preview / export bytes", data.count, exported.count)
            var lower = options
            lower.quality = 80
            let small = try preview.jpeg(lower)
            precondition(small.count < data.count)
        }
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let test = Benchmark(defaults: defaults)
        for mode in [Performance.auto, .fast] {
            await test.run(sony, mode: mode)
            guard let run = test.history.first, run.mode == mode.rawValue else { fatalError(test.phase) }
            print(run.device, run.mode, run.times, "median", run.median, "worker limit", test.batch.workerLimit)
            precondition(!FileManager.default.fileExists(atPath: test.batch.outputFolder!.path))
        }
        precondition(Benchmark(defaults: defaults).history.count == 2)
        let interrupted = Task { await test.run(sony, mode: .fast) }
        while !test.running { await Task.yield() }
        test.cancel()
        await interrupted.value
        precondition(test.phase == "Benchmark canceled" && test.history.count == 2)
        precondition(!FileManager.default.fileExists(atPath: test.batch.outputFolder!.path))
        test.clear()
        precondition(Benchmark(defaults: defaults).history.isEmpty)
        print("Passed")
    }
}
