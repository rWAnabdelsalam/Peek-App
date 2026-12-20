import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// The import sheet: Photos, camera, Files, or the bundled sample.
struct ImportView: View {
    @Environment(AppServices.self) private var services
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
        .task { if model == nil { model = ImportViewModel(services: services) } }
    }

    @ViewBuilder
    private func content(_ model: ImportViewModel) -> some View {
        switch model.phase {
        case .idle:
            sourcePicker(model)
        case .reading:
            VStack(spacing: 16) {
                ProgressView()
                Text("Reading the program on your iPhone…")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .read(let lines):
            RecognizedLinesView(lines: lines)
        case .failed(let message):
            EmptyStateView(title: "Couldn't import", message: LocalizedStringKey(message)) {
                Button("Try Again") { model.reset() }.buttonStyle(.glassProminent)
            }
        }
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
                Button { model.useSample() } label: {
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

#Preview {
    ImportView().environment(AppServices.preview())
}
