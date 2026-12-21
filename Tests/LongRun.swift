import Foundation
@main struct LongRun {
    @MainActor static func main() async throws {
        let batch = Batch()
        let source = URL(fileURLWithPath: CommandLine.arguments[1])
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        var settings = Options()
        settings.sequence = true
        settings.performance = .fast
        for count in [1,60] {
            var peak = 0
            batch.add(Array(repeating: source, count: count), to: root, options: settings)
            while batch.running {
                peak = max(peak, batch.active.count)
                try await Task.sleep(for: .milliseconds(20))
            }
            precondition(batch.converted == count)
            print(CommandLine.arguments[0],count, batch.elapsed, peak)
        }
    }
}
