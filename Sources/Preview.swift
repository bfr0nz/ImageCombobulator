import SwiftUI
import UniformTypeIdentifiers
import ImageIO

@MainActor func chooseRAW() -> URL? {
    let panel = NSOpenPanel()
    panel.allowedContentTypes = [.rawImage]
    return panel.runModal() == .OK ? panel.url : nil
}

struct PreviewInput: Identifiable {
    let url: URL
    var id: URL { url }
}

struct QualityPreview: View {
    let url: URL
    let converter: Converter
    @Binding var options: Options
    @ViewState var quality: Double
    @ViewState private var rendered: RenderedPhoto?
    @ViewState private var jpeg: CGImage?
    @ViewState private var encodedQuality = 0
    @ViewState private var bytes = 0
    @ViewState private var split = 0.5
    @ViewState private var zoom = false
    @ViewState private var error: String?
    @Environment(\.displayScale) private var scale
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Label("Quality preview", systemImage: "rectangle.split.2x1").font(.title2.bold())
                Text(url.lastPathComponent).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                Spacer()
                Toggle("100%", isOn: $zoom).toggleStyle(.button)
            }
            ZStack {
                Color.black
                if let rendered, let jpeg {
                    if zoom {
                        ScrollView([.horizontal, .vertical]) {
                            comparison(rendered.pixels, jpeg)
                                .frame(width: CGFloat(jpeg.width) / scale, height: CGFloat(jpeg.height) / scale)
                        }.defaultScrollAnchor(.center)
                    } else {
                        comparison(rendered.pixels, jpeg)
                            .aspectRatio(CGFloat(jpeg.width) / CGFloat(jpeg.height), contentMode: .fit)
                    }
                } else if let error { Text(error).foregroundStyle(.white).padding() }
                else { ProgressView().controlSize(.large).colorScheme(.dark) }
            }.frame(height: 378).clipShape(RoundedRectangle(cornerRadius: 12))
            HStack {
                Text("Before compression")
                Slider(value: $split, in: 0...1).accessibilityLabel("Comparison divider")
                Text("JPEG")
            }
            HStack {
                Text("Quality")
                Slider(value: $quality, in: 80...100, step: 1).accessibilityLabel("Preview JPEG quality")
                Text("\(Int(quality))%").monospacedDigit()
                if jpeg != nil && encodedQuality != Int(quality) { ProgressView().controlSize(.small) }
                else if let jpeg {
                    Text("\(jpeg.width) × \(jpeg.height)  ·  " + ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
                        .foregroundStyle(.secondary)
                }
            }
            HStack {
                Button("Cancel") { dismiss() }.keyboardShortcut(.cancelAction)
                Spacer()
                Button("Use Quality") { options.quality = Int(quality); dismiss() }
                    .keyboardShortcut(.defaultAction).disabled(jpeg == nil || encodedQuality != Int(quality))
            }
        }.padding(20).frame(width: 740)
        .task {
            let settings = options
            do {
                rendered = try await Task.detached(priority: .userInitiated) { [converter, url] in
                    try converter.preview(url, options: settings)
                }.value
            } catch { self.error = error.localizedDescription }
        }
        .task(id: rendered == nil ? -1 : Int(quality)) {
            guard let rendered else { return }
            var settings = options
            settings.quality = Int(quality)
            error = nil
            do {
                try await Task.sleep(for: .milliseconds(160))
                let result = try await Task.detached(priority: .userInitiated) { [settings] in
                    let data = try rendered.jpeg(settings)
                    guard let source = CGImageSourceCreateWithData(data as CFData, nil),
                          let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
                    else { throw PhotoError.jpeg }
                    return (image, data.count)
                }.value
                try Task.checkCancellation()
                jpeg = result.0
                bytes = result.1
                encodedQuality = settings.quality
            } catch {
                if !Task.isCancelled { jpeg = nil; self.error = error.localizedDescription }
            }
        }
        .onDisappear { converter.releaseCaches() }
    }

    private func comparison(_ before: CGImage, _ after: CGImage) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Image(decorative: after, scale: 1).resizable()
                Image(decorative: before, scale: 1).resizable()
                    .mask(alignment: .leading) { Rectangle().frame(width: geo.size.width * split) }
                Rectangle().fill(.white).frame(width: 1).offset(x: geo.size.width * split)
            }
        }
    }
}

// Select the property wrapper on Command Line Tools without the SwiftUI macro plugin.
typealias ViewState<Value> = SwiftUI.State<Value>
