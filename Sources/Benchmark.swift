import SwiftUI

struct BenchmarkResult: Codable {
    let date: Date
    let device: String
    let file: String
    let mode: String
    let times: [Double]
    var median: Double { times.sorted()[times.count / 2] }
    static let count = 12
}

@MainActor final class Benchmark: ObservableObject {
    let batch = Batch()
    @Published var phase = ""
    @Published var running = false
    @Published var history: [BenchmarkResult] = []
    private var stopping = false
    private let defaults: UserDefaults
    private let key = "benchmarkHistory.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let saved = try? JSONDecoder().decode([BenchmarkResult].self, from: data) {
            history = saved.filter { $0.times.count == 3 }
        }
    }

    func clear() {
        history = []
        defaults.removeObject(forKey: key)
    }

    func cancel() {
        stopping = true
        batch.cancel()
    }

    func run(_ url: URL, mode: Performance) async {
        guard !running else { return }
        stopping = false
        running = true
        defer { running = false }
        var options = Options()
        options.performance = mode
        options.sequence = true
        var times: [Double] = []
        for round in 0...3 {
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            defer { try? FileManager.default.removeItem(at: folder) }
            phase = round == 0 ? "Warming up…" : "Run \(round) of 3"
            let count = round == 0 ? 1 : BenchmarkResult.count
            batch.add(Array(repeating: url, count: count), to: folder, options: options)
            while batch.running { try? await Task.sleep(for: .milliseconds(75)) }
            if stopping || batch.canceled { phase = "Benchmark canceled"; return }
            guard batch.converted == count else {
                phase = batch.errors.first ?? "Unable to benchmark this RAW file."
                return
            }
            if round > 0 { times.append(batch.elapsed) }
        }
        let result = BenchmarkResult(date: Date(), device: batch.converter.device,
                                     file: url.lastPathComponent, mode: mode.rawValue, times: times)
        history = Array(([result] + history).prefix(10))
        defaults.set(try? JSONEncoder().encode(history), forKey: key)
        phase = "Benchmark complete"
    }
}

struct BenchmarkView: View {
    @StateObject private var test = Benchmark()
    @Environment(\.dismiss) private var dismiss
    @ViewState var mode: Performance
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("RAW benchmark", systemImage: "speedometer").font(.title2.bold())
            Text("One warm-up, then three timed batches of 12 exports of the same RAW. Full resolution, sRGB, 98% JPEG. Temporary JPEGs are removed after each batch.")
                .fixedSize(horizontal: false, vertical: true)
            Picker("Mode", selection: $mode) {
                ForEach(Performance.allCases, id: \.self) { Text($0.rawValue) }
            }.pickerStyle(.segmented).disabled(test.running)
            HStack {
                if test.running {
                    ProgressView().controlSize(.small)
                    Button("Cancel") { test.cancel() }
                } else {
                    Button("Choose RAW and Run…") {
                        if let url = chooseRAW() { Task { await test.run(url, mode: mode) } }
                    }.buttonStyle(.borderedProminent)
                }
                Text(test.phase).foregroundStyle(.secondary).lineLimit(3)
            }
            if test.running { Dashboard(batch: test.batch, mode: mode, compact: true).frame(maxWidth: .infinity) }
            else {
                Divider()
                HStack {
                    Text("Recent results").font(.headline)
                    Spacer()
                    Button("Clear History") { test.clear() }.disabled(test.history.isEmpty)
                }
                ScrollView {
                    if test.history.isEmpty { Text("Results stay on this Mac.").foregroundStyle(.secondary) }
                    ForEach(test.history, id: \.date) { run in
                        VStack(alignment: .leading, spacing: 5) {
                            Text(run.file + " · " + run.mode).font(.headline).lineLimit(1).truncationMode(.middle)
                            Text(String(format: "%.2f photos/s   ·   Median %.2f s", Double(BenchmarkResult.count) / run.median, run.median))
                                .font(.title3.monospacedDigit()).foregroundStyle(.teal)
                            Text(run.times.map { String(format: "%.2f s", $0) }.joined(separator: "   /   "))
                            Text(run.device + "   ·   " + run.date.formatted()).foregroundStyle(.secondary)
                            Divider()
                        }
                    }
                }.frame(maxWidth: .infinity).frame(height: 230)
            }
            HStack { Spacer(); Button("Done") { dismiss() }.disabled(test.running).keyboardShortcut(.defaultAction) }
        }.padding(22).frame(width: 530).interactiveDismissDisabled(test.running)
    }
}
