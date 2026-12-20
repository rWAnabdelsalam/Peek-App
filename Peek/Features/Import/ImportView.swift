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
        VStack(spacing: 16) {
            ProgressView()
            Text(text)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func sourcePicker(_ model: ImportViewModel) -> some View {
        List {
            Section {
                PhotosPicker(selection: $photoItems, maxSelectionCount: ImportLimits.maxImages, matching: .images) {
                    Label("Choose Photos or Screenshots", systemImage: "photo.on.rectangle")
                }
                if DocumentScanner.isSupported {
                    Button { showingScanner = true } label: {
                        Label("Scan with Camera", systemImage: "doc.viewfinder")
                    }
                }
                Button { showingFiles = true } label: {
                    Label("Choose a PDF or File", systemImage: "folder")
                }
            } footer: {
                Text("Several photos of one program are read together. Everything stays on your iPhone.")
            }
            Section {
                Button { Task { await model.useSample() } } label: {
                    Label("Try the Sample Program", systemImage: "sparkles.rectangle.stack")
                }
                .accessibilityIdentifier("import.sample")
            }
        }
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

#if DEBUG
#Preview {
    ImportView().previewEnvironment()
}
#endif
