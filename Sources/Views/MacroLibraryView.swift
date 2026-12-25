import SwiftUI
import UniformTypeIdentifiers

/// Tài liệu JSON phục vụ xuất file qua `fileExporter`.
struct JSONExportDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

/// Thư viện kịch bản Macro: lưu trữ, tạo mới, nhân bản, xuất/nhập JSON.
struct MacroLibraryView: View {
    @EnvironmentObject private var store: MacroStore
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc: JSONExportDocument?
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            List {
                Section("Danh sách kịch bản (\(store.profiles.count))") {
                    ForEach(store.profiles) { profile in
                        Button {
                            store.selectedProfileID = profile.id
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: store.selectedProfileID == profile.id ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(store.selectedProfileID == profile.id ? Color.accentColor : .secondary)
                                    .font(.title3)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(profile.name)
                                        .font(.headline)
                                        .foregroundStyle(.primary)
                                    Text("\(profile.steps.count) bước • \(profile.settings.stopMode.displayName)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    if !profile.note.isEmpty {
                                        Text(profile.note)
                                            .font(.caption2)
                                            .foregroundStyle(.tertiary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                if let idx = store.profiles.firstIndex(where: { $0.id == profile.id }) {
                                    store.deleteProfiles(at: IndexSet(integer: idx))
                                }
                            } label: {
                                Label("Xóa", systemImage: "trash")
                            }

                            Button {
                                store.duplicateProfile(profile)
                            } label: {
                                Label("Nhân bản", systemImage: "doc.on.doc")
                            }
                            .tint(.blue)
                        }
                    }
                    .onDelete { offsets in
                        store.deleteProfiles(at: offsets)
                    }
                }

                Section("Sao lưu & Chia sẻ (JSON)") {
                    Button {
                        do {
                            let data = try store.exportJSONData()
                            exportDoc = JSONExportDocument(data: data)
                            showExporter = true
                        } catch {
                            alertMessage = "Không thể xuất JSON: \(error.localizedDescription)"
                        }
                    } label: {
                        Label("Xuất toàn bộ Macro (.json)", systemImage: "square.and.arrow.up")
                    }

                    Button {
                        showImporter = true
                    } label: {
                        Label("Nhập kịch bản từ file JSON", systemImage: "square.and.arrow.down")
                    }
                }
            }
            .navigationTitle("Thư viện Macro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        _ = store.createProfile(name: "Macro #\(store.profiles.count + 1)")
                    } label: {
                        Label("Tạo mới", systemImage: "plus")
                    }
                }
            }
            .fileExporter(
                isPresented: $showExporter,
                document: exportDoc,
                contentType: .json,
                defaultFilename: "TapFlowMacros"
            ) { result in
                if case .failure(let error) = result {
                    alertMessage = "Xuất file thất bại: \(error.localizedDescription)"
                } else {
                    alertMessage = "Đã xuất kịch bản JSON thành công."
                }
            }
            .fileImporter(
                isPresented: $showImporter,
                allowedContentTypes: [.json]
            ) { result in
                switch result {
                case .success(let url):
                    guard url.startAccessingSecurityScopedResource() else { return }
                    defer { url.stopAccessingSecurityScopedResource() }
                    do {
                        let data = try Data(contentsOf: url)
                        let count = try store.importJSONData(data)
                        alertMessage = "Đã nhập thành công \(count) kịch bản Macro."
                    } catch {
                        alertMessage = "File JSON không hợp lệ: \(error.localizedDescription)"
                    }
                case .failure(let error):
                    alertMessage = "Không thể mở file: \(error.localizedDescription)"
                }
            }
            .alert("Thông báo", isPresented: Binding(
                get: { alertMessage != nil },
                set: { if !$0 { alertMessage = nil } }
            )) {
                Button("Đóng", role: .cancel) {}
            } message: {
                Text(alertMessage ?? "")
            }
        }
    }
}
