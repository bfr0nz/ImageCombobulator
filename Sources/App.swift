import SwiftUI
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


struct ConverterView: View {
    @StateObject private var batch = Batch()
    @AppStorage("destination") private var destination = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Pictures/Converted").path
    @AppStorage("quality") private var quality = 98
    private var folder: URL { URL(fileURLWithPath: destination, isDirectory: true) }

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 46, height: 46)
                VStack(alignment: .leading, spacing: 2) {
                    Text("ImageCombobulator").font(.title2.bold())
                    Text("Sony RAW to JPEG").foregroundStyle(.secondary)
                }
                Spacer()
            }
            VStack(spacing: 10) {
                Image(systemName: batch.targeted ? "arrow.down.circle.fill" : "photo.on.rectangle.angled")
                    .font(.system(size: 38, weight: .medium)).foregroundStyle(accent)
                Text(batch.targeted ? "Release to convert" : "Drop ARW files or folders here").font(.title2.weight(.semibold))
                HStack {
                    Button("Choose Photos…", action: choosePhotos)
                    Button("Convert Folder…", action: chooseSourceFolder)
                        .buttonStyle(.borderedProminent)
                }.disabled(batch.stopping)
            }
            .frame(maxWidth: .infinity).frame(height: 184)
            .background(accent.opacity(batch.targeted ? 0.17 : 0.055), in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(accent.opacity(batch.targeted ? 1 : 0.55),
                        style: StrokeStyle(lineWidth: 1.6, dash: [7, 5])))
            .contentShape(Rectangle())
            .dropDestination(for: URL.self) { urls, _ in
                guard !batch.stopping else { return false }
                batch.add(urls, to: folder, quality: quality)
                return true
            } isTargeted: { batch.targeted = $0 }
            VStack(spacing: 10) {
                row("Destination", "folder") {
                    Text((destination as NSString).abbreviatingWithTildeInPath)
                        .lineLimit(1).truncationMode(.middle).help(destination)
                    Spacer(minLength: 4)
                    Button("Choose…", action: chooseFolder)
                }
                Divider()
                row("JPEG Quality", "slider.horizontal.3") {
                    Picker("JPEG Quality", selection: $quality) {
                        ForEach([100, 99, 98, 95, 90, 85, 80], id: \.self) { Text("\($0)%").tag($0) }
                    }.labelsHidden().frame(width: 94)
                }
                Divider()
                row("Resolution", "arrow.up.left.and.arrow.down.right") { Text("Original") }
                Divider()
                row("Color Space", "circle.hexagongrid") { Text("sRGB") }
            }
            .padding(16).background(.background, in: RoundedRectangle(cornerRadius: 14))
            .disabled(batch.running)
            VStack(spacing: 8) {
                if batch.scanning {
                    ProgressView().progressViewStyle(.linear)
                } else {
                    ProgressView(value: batch.progress).tint(accent)
                }
                HStack {
                    Text(batch.status).fontWeight(.medium)
                    Spacer()
                    if batch.running {
                        Button("Cancel") { batch.stopping = true }.disabled(batch.stopping)
                    } else if !batch.errors.isEmpty {
                        Button("View Errors") { batch.showingErrors = true }
                    }
                    if !batch.running && batch.converted > 0 {
                        Button("Show in Finder") { NSWorkspace.shared.open(batch.outputFolder ?? folder) }
                    }
                    if !batch.scanning && !batch.queue.isEmpty {
                        Text("\(Int(batch.progress * 100))%").monospacedDigit().foregroundStyle(.secondary)
                    }
                }.frame(minHeight: 24)
                if batch.running && !batch.scanning && batch.done < batch.queue.count {
                    Text(batch.queue[batch.done].lastPathComponent).lineLimit(1).truncationMode(.middle)
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                if batch.outputFolder != nil && !batch.scanning {
                    Text("\(batch.skipped) skipped due to unsupported file type")
                        .foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(26).frame(width: 560)
        .sheet(isPresented: $batch.showingErrors) {
            VStack(alignment: .leading) {
                Text("Conversion errors").font(.headline)
                ScrollView { Text(batch.errors.joined(separator: "\n\n")).textSelection(.enabled) }
                Button("Done") { batch.showingErrors = false }.keyboardShortcut(.defaultAction)
            }.padding(20).frame(width: 460, height: 300)
        }
    }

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
        panel.message = "Convert ARW files in this folder only. Subfolders are ignored."
        if panel.runModal() == .OK, let url = panel.url {
            batch.add([url], to: folder, quality: quality)
        }
    }

    private func choosePhotos() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [UTType(filenameExtension: "arw") ?? .rawImage]
        panel.prompt = "Convert"
        if panel.runModal() == .OK { batch.add(panel.urls, to: folder, quality: quality) }
    }
}
