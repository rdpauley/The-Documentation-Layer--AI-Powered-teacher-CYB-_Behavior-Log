import SwiftUI
import SwiftData
import UIKit

struct ExportView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let incidents: [Incident]
    let onComplete: () -> Void

    @State private var pdfURL: URL?
    @State private var pdfData: Data?
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Manual export") {
                    Text("\(incidents.count) incident\(incidents.count == 1 ? "" : "s") will be packaged into a PDF on this device. You decide where it goes.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        Task { await print() }
                    } label: {
                        Label("Print (AirPrint)", systemImage: "printer")
                    }
                    if let pdfURL {
                        ShareLink(item: pdfURL) {
                            Label("Share / Save to Files…", systemImage: "square.and.arrow.up")
                        }
                        .simultaneousGesture(TapGesture().onEnded {
                            ExportService.recordAudit(action: .shared, count: incidents.count, details: "Opened share sheet for \(incidents.count) incident\(incidents.count == 1 ? "" : "s").", in: context)
                        })
                    } else {
                        Button {
                            Task { await prepare() }
                        } label: {
                            Label("Prepare PDF…", systemImage: "doc.badge.gearshape")
                        }
                    }
                }

                Section("On-device only") {
                    Text("Documentation Layer never auto-exports or syncs your data. Every export is a deliberate action you take, and we log it locally so you have a record of what left this device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let error {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        onComplete()
                        dismiss()
                    }
                }
            }
            .task { await prepare() }
        }
    }

    private func prepare() async {
        guard pdfData == nil else { return }
        let data = ExportService.generatePDF(for: incidents)
        do {
            let url = try ExportService.writeToTempFile(pdf: data)
            pdfData = data
            pdfURL = url
        } catch {
            self.error = "Could not prepare PDF: \(error.localizedDescription)"
        }
    }

    private func print() async {
        if pdfData == nil { await prepare() }
        guard let pdfData else { return }
        ExportService.presentPrint(pdf: pdfData)
        ExportService.recordAudit(action: .printed, count: incidents.count, details: "Sent \(incidents.count) incident\(incidents.count == 1 ? "" : "s") to AirPrint.", in: context)
    }
}
