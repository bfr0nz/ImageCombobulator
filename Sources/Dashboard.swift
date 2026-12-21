import SwiftUI
import Charts

private func footprint() -> String {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout.size(ofValue: info) / MemoryLayout<integer_t>.stride)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    guard result == KERN_SUCCESS else { return "Unavailable" }
    return ByteCountFormatter.string(fromByteCount: Int64(info.phys_footprint), countStyle: .memory)
}

struct Dashboard: View {
    @ObservedObject var batch: Batch
    let mode: Performance
    var compact = false

    private func metric(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit().fontWeight(.medium)
        }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            let seconds = max(batch.elapsed, 0.001)
            let samples = batch.rates
            let selected = batch.outputFolder == nil ? mode : batch.options.performance
            VStack(alignment: .leading, spacing: compact ? 7 : 13) {
                Label(batch.converter.device, systemImage: "cpu").font(.headline)
                Text(selected.rawValue).foregroundStyle(.secondary)
                Divider()
                Text("Average throughput").font(.callout).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(String(format: "%.2f", Double(batch.converted) / seconds))
                        .font(.system(size: 38, weight: .semibold, design: .rounded)).monospacedDigit()
                        .contentTransition(.numericText())
                    Text("photos/s").foregroundStyle(.secondary)
                }
                Chart(Array(samples.indices), id: \.self) { i in
                    AreaMark(x: .value("Export", i), y: .value("Photos/s", samples[i]))
                        .foregroundStyle(LinearGradient(colors: [.cyan.opacity(0.36), .cyan.opacity(0.02)], startPoint: .top, endPoint: .bottom))
                    LineMark(x: .value("Export", i), y: .value("Photos/s", samples[i]))
                        .foregroundStyle(.teal)
                }
                .chartXAxis(.hidden).frame(height: compact ? 66 : 110)
                .overlay { if samples.isEmpty { Text("Waiting for exports").foregroundStyle(.secondary) } }
                Text("Batch average · Last 80 exports").font(.caption).foregroundStyle(.secondary)
                metric("Output", String(format: "%.1f MP/s", Double(batch.pixelCount) / seconds / 1e6))
                metric("Active time", String(format: "%.1f s", batch.elapsed))
                Divider()
                metric("Active exports", String(batch.active.count))
                metric("Worker limit", String(batch.outputFolder == nil ? (selected == .fast ? min(2, selected.workers) : selected.workers) : batch.workerLimit))
                metric("App memory", footprint())
                metric("Memory pressure", batch.memoryLimited ? "Elevated" : "Normal")
                metric("Low Power Mode", ProcessInfo.processInfo.isLowPowerModeEnabled ? "On" : "Off")
            }
            .padding(18).frame(width: compact ? 360 : 260)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}
