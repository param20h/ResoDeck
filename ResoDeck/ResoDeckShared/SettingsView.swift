import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @AppStorage("resodeck.appearance") private var appearance = "system"
    @Query private var items: [TrackableItemEntity]
    @Query private var expenses: [ExpenseEntity]

    @State private var isExporting = false
    @State private var isImporting = false
    @State private var exportDocument = ResoDeckExportDocument(data: Data())
    @State private var exportType: UTType = .json
    @State private var alertMessage: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) {
                        Text("System").tag("system")
                        Text("Light").tag("light")
                        Text("Dark").tag("dark")
                    }
                    .pickerStyle(.segmented)
                }

                Section("Your data") {
                    LabeledContent("Trackable items", value: "\(items.filter { $0.deletedAt == nil }.count)")
                    LabeledContent("Expenses", value: "\(expenses.filter { $0.deletedAt == nil }.count)")
                    Button("Export JSON") { prepareExport(as: .json) }
                    Button("Export CSV") { prepareExport(as: .commaSeparatedText) }
                    Button("Import JSON or CSV", systemImage: "square.and.arrow.down") {
                        isImporting = true
                    }
                    Text("Exports stay on your device until you choose where to save or share them. Imports merge by record ID and queue changes for sync.")
                        .font(.caption)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                }

                Section("Privacy") {
                    Text("ResoDeck stores your data locally first. Supabase sync is optional; only your publishable key belongs in app configuration.")
                        .font(.caption)
                        .foregroundStyle(ResoDeckPalette.secondaryInk)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ResoDeckPalette.cream)
            .navigationTitle("Settings")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: exportDocument,
                contentType: exportType,
                defaultFilename: "resodeck-export"
            ) { result in
                if case .failure(let error) = result {
                    alertMessage = "Export failed: \(error.localizedDescription)"
                }
            }
            .fileImporter(
                isPresented: $isImporting,
                allowedContentTypes: [.json, .commaSeparatedText],
                allowsMultipleSelection: false,
                onCompletion: importFile
            )
            .alert("ResoDeck data", isPresented: alertIsPresented) {
                Button("OK", role: .cancel) { alertMessage = nil }
            } message: {
                Text(alertMessage ?? "The operation could not be completed.")
            }
        }
        .fontDesign(.rounded)
    }

    private var alertIsPresented: Binding<Bool> {
        Binding(
            get: { alertMessage != nil },
            set: { if !$0 { alertMessage = nil } }
        )
    }

    private func prepareExport(as type: UTType) {
        do {
            let records = try ResoDeckDataTransfer.exportRecords(in: modelContext)
            let data = type == .json
                ? try ResoDeckDataTransfer.jsonData(from: records)
                : ResoDeckDataTransfer.csvData(from: records)
            exportDocument = ResoDeckExportDocument(data: data)
            exportType = type
            isExporting = true
        } catch {
            alertMessage = "Export failed: \(error.localizedDescription)"
        }
    }

    private func importFile(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            let hasAccess = url.startAccessingSecurityScopedResource()
            defer {
                if hasAccess { url.stopAccessingSecurityScopedResource() }
            }
            let data = try Data(contentsOf: url)
            let records = try ResoDeckDataTransfer.decodeRecords(
                from: data,
                isCSV: url.pathExtension.lowercased() == "csv"
            )
            try ResoDeckDataTransfer.importRecords(records, into: modelContext)
            alertMessage = "Imported \(records.count) records."
        } catch {
            alertMessage = "Import failed: \(error.localizedDescription)"
        }
    }
}
