import SwiftUI
import UserNotifications
import UniformTypeIdentifiers

private let accent = Color(red: 0.14, green: 0.51, blue: 0.86)

@main struct ImageCombobulator: App {
    init() {
        SingleInstance.start()
    }

    var body: some Scene {
        Window("ImageCombobulator", id: "converter") {
            ConverterView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
    }
}



@MainActor final class Preferences: ObservableObject {
    @Published var value: Options {
        didSet {
            if let data = try? JSONEncoder().encode(value) {
                UserDefaults.standard.set(data, forKey: "exportOptions")
            }
        }
    }
    init() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: "exportOptions"), let saved = try? JSONDecoder().decode(Options.self, from: data) {
            value = saved
        } else {
            var initial = Options()
            initial.quality = defaults.object(forKey: "quality") as? Int ?? 98
            value = initial
        }
    }
}

struct ConverterView: View {
    @AppStorage("showDashboard") private var showDashboard = false
    @ViewState private var showBenchmark = false
    @ViewState private var preview: PreviewInput?
    @StateObject private var batch = Batch()
    @StateObject private var settings = Preferences()
    @AppStorage("destination") private var destination = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Pictures/Converted").path
    private var folder: URL { URL(fileURLWithPath: destination, isDirectory: true) }
    private var invalidSize: Bool {
        settings.value.resolution == .custom && (!(1...65535).contains(settings.value.width) || !(1...65535).contains(settings.value.height))
    }
    var body: some View {
        HStack(spacing: 0) {
            controls
            if showDashboard {
                Dashboard(batch: batch, mode: settings.value.performance).padding(.trailing, 20)
            }
        }
        .sheet(isPresented: $showBenchmark) { BenchmarkView(mode: settings.value.performance) }
        .sheet(item: $preview) { item in
            QualityPreview(url: item.url, converter: batch.converter, options: $settings.value,
                           quality: Double(settings.value.quality))
        }
    }

    private var controls: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ImageCombobulator").font(.title2.bold())
                    Text("Camera RAW to JPEG").foregroundStyle(.secondary)
                }
                Spacer()
                Button { showBenchmark = true } label: {
                    Label("Benchmark", systemImage: "speedometer")
                }.disabled(batch.running)
                Button { showDashboard.toggle() } label: {
                    Image(systemName: "chart.xyaxis.line").foregroundStyle(showDashboard ? Color.accentColor : .primary)
                }.help("Toggle performance dashboard").accessibilityLabel("Toggle performance dashboard")
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) { batch.advanced.toggle() }
                } label: {
                    Label(batch.advanced ? "Done" : "Options", systemImage: batch.advanced ? "checkmark" : "slider.horizontal.3")
                }.disabled(batch.running)
            }
            if batch.advanced {
                advanced
            } else {
                dropArea
                basic
            }
            results
        }
        .padding(.horizontal, 22).padding(.vertical, 16)
        .frame(width: 596)
        .background(LinearGradient(colors: [accent.opacity(0.06), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
        .sheet(isPresented: $batch.showingErrors) {
            VStack(alignment: .leading) {
                Text("Conversion errors").font(.headline)
                ScrollView { Text(batch.errors.joined(separator: "\n\n")).textSelection(.enabled) }
                Button("Done") { batch.showingErrors = false }.keyboardShortcut(.defaultAction)
            }.padding(20).frame(width: 460, height: 300)
        }
    }

    private var dropArea: some View {
        VStack(spacing: 10) {
            Image(systemName: batch.targeted ? "arrow.down.circle.fill" : "photo.stack")
                .font(.system(size: 32, weight: .medium)).foregroundStyle(.blue)
                .scaleEffect(batch.targeted ? 1.12 : 1)
            Text(batch.targeted ? "Release to convert" : "Drop RAW files or folders here")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
            HStack(spacing: 10) {
                Button("Preview…") {
                    if let url = chooseRAW() { preview = PreviewInput(url: url) }
                }.disabled(batch.running)
                Button("Choose Photos…", action: choosePhotos)
                Button("Convert Folder…", action: chooseSourceFolder).buttonStyle(.borderedProminent)
            }.disabled(batch.stopping || invalidSize)
        }
        .frame(maxWidth: .infinity).frame(height: batch.running ? 125 : 146)
        .background(LinearGradient(colors: [accent.opacity(batch.targeted ? 0.23 : 0.09), Color.teal.opacity(0.06)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(accent.opacity(batch.targeted ? 1 : 0.55),
                 style: StrokeStyle(lineWidth: 1.5, dash: [7, 5])))
        .animation(.easeInOut(duration: 0.18), value: batch.targeted)
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { urls, _ in
            guard !batch.stopping, !invalidSize else { return false }
            batch.add(urls, to: folder, options: settings.value)
            return true
        } isTargeted: { batch.targeted = $0 }
    }

    private var basic: some View {
        VStack(spacing: 8) {
            row("Destination", "folder") {
                Button(action: chooseFolder) {
                    HStack {
                        Image(systemName: "folder.fill").foregroundStyle(.blue)
                        Text((destination as NSString).abbreviatingWithTildeInPath)
                            .lineLimit(1).truncationMode(.middle)
                        Spacer()
                        Text("Choose…").foregroundStyle(.blue)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help(destination)
            }
            Divider()
            row("JPEG Quality", "dial.medium") {
                Slider(value: Binding(get: { Double(settings.value.quality) },
                                      set: { settings.value.quality = Int($0) }), in: 80...100, step: 1)
                    .accessibilityLabel("JPEG Quality")
                Text("\(settings.value.quality)%").monospacedDigit().fontWeight(.semibold).frame(width: 44)
            }
            Divider()
            row("Resolution", "arrow.up.left.and.arrow.down.right") {
                Picker("Resolution", selection: $settings.value.resolution) {
                    ForEach(Resolution.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden()
            }
            if settings.value.resolution == .custom {
                row("Fit within", "aspectratio") {
                    dimension("Width", $settings.value.width)
                    Text("×")
                    dimension("Height", $settings.value.height)
                    Text(invalidSize ? "Use 1–65535 px" : "px · No upscaling")
                        .foregroundStyle(invalidSize ? Color.red : .secondary)
                }
            }
            Divider()
            row("Color Space", "circle.hexagongrid") {
                Picker("Color Space", selection: $settings.value.profile) {
                    ForEach(Profile.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.labelsHidden()
            }
            Divider()
            HStack {
                Toggle("Skip existing JPEGs", isOn: $settings.value.skipExisting)
                Spacer()
                Toggle("Include subfolders", isOn: $settings.value.recursive)
                Spacer()
                Toggle("Keep structure", isOn: $settings.value.preserveFolders).disabled(!settings.value.recursive)
            }.frame(minHeight: 24)
        }
        .panel().disabled(batch.running)
    }

    private func dimension(_ title: String, _ binding: Binding<Int>) -> some View {
        TextField(title, text: Binding(get: { binding.wrappedValue > 0 ? String(binding.wrappedValue) : "" },
            set: { binding.wrappedValue = Int($0.filter(\.isNumber).prefix(5)) ?? 0 })).frame(width: 72)
    }

    private var advanced: some View {
        VStack(alignment: .leading, spacing: 13) {
            Label("Metadata to keep", systemImage: "info.circle").font(.headline)
            Toggle("Camera, lens, exposure and capture date", isOn: $settings.value.camera)
            HStack {
                Toggle("Creator and copyright", isOn: $settings.value.copyright)
                Spacer()
                Toggle("GPS location", isOn: $settings.value.gps)
            }
            Divider()
            Label("File names", systemImage: "textformat").font(.headline)
            TextField("Optional prefix", text: $settings.value.prefix)
            HStack {
                Toggle("Include date", isOn: $settings.value.date)
                Spacer()
                Toggle("Replace original name with sequence", isOn: $settings.value.sequence)
            }
            Text("Example   " + settings.value.stem(for: URL(fileURLWithPath: "/DSC01353.ARW"), index: 1, capture: "2026:12:15") + ".jpg")
                .font(.callout.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            Divider()
            Label("Processing", systemImage: "cpu").font(.headline)
            Picker("Processing", selection: $settings.value.performance) {
                ForEach(Performance.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.labelsHidden().pickerStyle(.segmented)
            Text("\(batch.converter.device)   ·   Up to \(settings.value.performance.workers) at a time")
                .foregroundStyle(.secondary)
            Toggle("Notify me when a batch finishes in the background", isOn: $settings.value.notify)
                .onChange(of: settings.value.notify) { _, enabled in
                    guard enabled else { return }
                    Task {
                        let granted = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
                        batch.notificationIssue = granted != true
                        if granted != true { settings.value.notify = false }
                    }
                }
            if batch.notificationIssue { Text("Allow notifications in System Settings to enable alerts.").foregroundStyle(.orange) }
        }.panel()
    }

    private var results: some View {
        VStack(alignment: .leading, spacing: 9) {
            if batch.running {
                HStack(spacing: 12) {
                    ZStack {
                        if let image = batch.thumbnail {
                            Image(decorative: image, scale: 2).resizable().scaledToFill()
                        } else { Image(systemName: "photo").foregroundStyle(.secondary) }
                    }.frame(width: 58, height: 58).background(.quaternary).clipShape(RoundedRectangle(cornerRadius: 9))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(batch.status).font(.headline)
                        if let file = batch.active.first {
                            Text(file.source.lastPathComponent).lineLimit(1).truncationMode(.middle).help(file.source.path)
                        }
                        if !batch.paused && !batch.scanning {
                            TimelineView(.periodic(from: .now, by: 1)) { _ in
                                Text(batch.timing).monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                    Spacer()
                    Button(batch.paused ? "Resume" : "Pause") { batch.togglePause() }.disabled(batch.stopping)
                    Button("Cancel") { batch.cancel() }.disabled(batch.stopping)
                }
                HStack {
                    if batch.scanning { ProgressView().progressViewStyle(.linear) }
                    else {
                        ProgressView(value: batch.progress).animation(.easeOut(duration: 0.22), value: batch.progress)
                        Text("\(Int(batch.progress * 100))%").monospacedDigit()
                    }
                }
                Text(batch.counts).foregroundStyle(.secondary)
                if batch.memoryLimited {
                    Text("Reducing parallel exports while memory is low.").foregroundStyle(.secondary)
                }
            } else if batch.outputFolder != nil {
                HStack {
                    Image(systemName: batch.canceled ? "stop.circle.fill" : batch.errors.isEmpty ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(batch.canceled ? Color.secondary : batch.errors.isEmpty ? .green : .orange)
                    Text(batch.status).font(.headline)
                    Spacer()
                    Text(Batch.duration(batch.elapsed)).monospacedDigit().foregroundStyle(.secondary)
                }
                Text(batch.counts + (batch.canceled ? "   ·   \(batch.queue.count - batch.done) canceled" : ""))
                if batch.originalBytes > 0 {
                    let reduction = 100 * (1 - Double(batch.jpegBytes)/Double(batch.originalBytes))
                    Text("RAW \(bytes(batch.originalBytes))  →  JPEG \(bytes(batch.jpegBytes))   ·   \(Int(abs(reduction).rounded()))% \(reduction >= 0 ? "smaller" : "larger")")
                        .foregroundStyle(.secondary)
                }
                HStack {
                    if !batch.errors.isEmpty {
                        Button("View Errors") { batch.showingErrors = true }
                        if batch.canRetry {
                            Button("Retry Failed") { batch.retry(to: folder) }
                                .help("Retry failed photos with the previous export settings and current destination")
                        }
                    }
                    Spacer()
                    if batch.converted > 0 {
                        Button("Show in Finder") { NSWorkspace.shared.open(batch.outputFolder ?? folder) }
                    }
                    Button("Done") { batch.reset() }.buttonStyle(.borderedProminent)
                }
            } else {
                HStack {
                    Label("Ready to convert", systemImage: "checkmark.circle").foregroundStyle(.secondary)
                    Spacer()
                    Text(batch.converter.device).font(.callout).foregroundStyle(.secondary)
                }
            }
        }.panel()
    }

    private func bytes(_ value: Int64) -> String { ByteCountFormatter.string(fromByteCount: value, countStyle: .file) }

    private func row<Content: View>(_ title: String, _ symbol: String,
                                    @ViewBuilder content: () -> Content) -> some View {
        HStack {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 20)
            Text(title).frame(width: 105, alignment: .leading)
            content()
        }.frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
    }

    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.directoryURL = folder
        panel.prompt = "Choose"
        if panel.runModal() == .OK, let url = panel.url { destination = url.path }
    }

    private func chooseSourceFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.prompt = "Convert Folder"
        panel.message = settings.value.recursive ? "Include RAW files in subfolders." : "Convert RAW files in this folder only."
        if panel.runModal() == .OK, let url = panel.url {
            batch.add([url], to: folder, options: settings.value)
        }
    }

    private func choosePhotos() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.rawImage]
        panel.prompt = "Convert"
        if panel.runModal() == .OK { batch.add(panel.urls, to: folder, options: settings.value) }
    }
}

private extension View {
    func panel() -> some View {
        self.frame(maxWidth: .infinity, alignment: .leading).padding(15)
            .background(.background, in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.primary.opacity(0.07)))
    }
}
