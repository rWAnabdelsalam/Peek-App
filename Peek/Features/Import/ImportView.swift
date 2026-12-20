import PhotosUI
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

/// The import sheet: Photos, camera, Files, or the bundled sample.
struct ImportView: View {
    /// A file or link opened from another app, imported straight away.
    var openedURL: URL? = nil
    @Environment(AppServices.self) private var services
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var model: ImportViewModel?
    @State private var photoItems: [PhotosPickerItem] = []
    @State private var showingFiles = false
    @State private var showingScanner = false

    var body: some View {
        NavigationStack {
            Group {
                if let model {
                    content(model)
                } else {
                    ProgressView()
                }
            }
            .navigationTitle("Import a Program")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
        .task {
            guard model == nil else { return }
            let model = ImportViewModel(services: services)
            self.model = model
            if let openedURL { await model.open(openedURL) }
        }
    }

    @ViewBuilder
    private func content(_ model: ImportViewModel) -> some View {
        switch model.phase {
        case .idle:
            sourcePicker(model)
        case .reading:
            progress("Reading the program on your iPhone…")
        case .extracting:
            progress("Finding sessions with Apple Intelligence…")
        case .review(let review):
            ReviewView(model: review) { dismiss() }
                .toolbar {
                    #if DEBUG
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink("Lines") { RecognizedLinesView(lines: review.lines) }
                    }
                    #endif
                }
        case .peekFile(let file):
            PeekFileConfirmView(file: file) {
                try ShareService.importFile(file, into: services.scheduleService(modelContext))
                dismiss()
            }
        case .unavailable(let status, let lines):
            ScrollView {
                AvailabilityView(status: status, onRetry: { Task { await model.extract(lines) } },
                                 onAddManually: { model.addByHand(lines) })
                    .padding()
            }
        case .failed(let message, let lines):
            EmptyStateView(title: "Couldn't import", message: LocalizedStringKey(message)) {
                HStack {
                    Button("Try Again") { model.reset() }.buttonStyle(.glass)
                    Button("Add Sessions by Hand") { model.addByHand(lines) }.buttonStyle(.glassProminent)
                }
            }
        }
    }

    private func progress(_ text: LocalizedStringKey) -> some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(Color.brandBlue)
                .symbolEffect(.variableColor.iterative, options: .repeating)
                .accessibilityHidden(true)
            Text(text)
                .font(.headline)
                .multilineTextAlignment(.center)
            ProgressView()
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PeekBackdrop().ignoresSafeArea())
    }

    private func sourcePicker(_ model: ImportViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PeekMetrics.gap) {
                Text("Where's the program?")
                    .font(PeekFont.display)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 8)
                Grid(horizontalSpacing: PeekMetrics.gap, verticalSpacing: PeekMetrics.gap) {
                    GridRow {
                        PhotosPicker(selection: $photoItems, maxSelectionCount: ImportLimits.maxImages, matching: .images) {
                            SourceTile(title: "Photos or screenshots", systemImage: "photo.on.rectangle", style: .blue)
                        }
                        .buttonStyle(.plain)
                        if DocumentScanner.isSupported {
                            Button { showingScanner = true } label: {
                                SourceTile(title: "Scan with camera", systemImage: "doc.viewfinder", style: .ink)
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button { showingFiles = true } label: {
                                SourceTile(title: "PDF or file", systemImage: "folder", style: .ink)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    GridRow {
                        if DocumentScanner.isSupported {
                            Button { showingFiles = true } label: {
                                SourceTile(title: "PDF or file", systemImage: "folder", style: .surface)
                            }
                            .buttonStyle(.plain)
                        }
                        Button { Task { await model.useSample() } } label: {
                            SourceTile(title: "Try the sample", systemImage: "sparkles", style: .yellow)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text("Try the Sample Program"))
                        .accessibilityIdentifier("import.sample")
                    }
                }
                Label("Several photos of one program are read together. Everything stays on your iPhone.", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
            }
            .padding(PeekMetrics.padding)
        }
        .background(PeekBackdrop().ignoresSafeArea())
        .onChange(of: photoItems) { _, items in
            guard !items.isEmpty else { return }
            Task {
                var images: [Data] = []
                for item in items {
                    if let data = try? await item.loadTransferable(type: Data.self) { images.append(data) }
                }
                photoItems = []
                await model.run(.images(images))
            }
        }
        .fileImporter(isPresented: $showingFiles, allowedContentTypes: [.pdf, .image, .peekProgram]) { result in
            if case .success(let url) = result {
                Task { await model.importFile(at: url) }
            }
        }
        .fullScreenCover(isPresented: $showingScanner) {
            DocumentScanner(onFinish: { pages in
                showingScanner = false
                Task { await model.run(.images(pages)) }
            }, onCancel: { showingScanner = false })
            .ignoresSafeArea()
        }
    }
}

/// One way to bring in a program, as a big tile.
private struct SourceTile: View {
    let title: LocalizedStringKey
    let systemImage: String
    let style: TileStyle

    var body: some View {
        Tile(style: style) {
            VStack(alignment: .leading, spacing: 0) {
                Image(systemName: systemImage)
                    .font(.title2.weight(.semibold))
                    .accessibilityHidden(true)
                Spacer(minLength: 28)
                Text(title)
                    .font(.headline)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(minHeight: 150)
        .contentShape(RoundedRectangle(cornerRadius: PeekMetrics.cardRadius))
    }
}

#if DEBUG
#Preview {
    ImportView().previewEnvironment()
}
#endif
