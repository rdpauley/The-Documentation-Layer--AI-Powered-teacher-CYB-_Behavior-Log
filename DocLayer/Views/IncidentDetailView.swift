import SwiftUI
import SwiftData

struct IncidentDetailView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var incident: Incident
    @State private var exportSheet: ExportSheetData?
    @State private var showShowAdmin: Bool = false

    var body: some View {
        Form {
            Section("Captured") {
                LabeledContent("Date", value: Incident.dateTimeFormatter.string(from: incident.createdAt))
            }

            Section("Structured fields") {
                editableRow("Period", text: Binding(get: { incident.period ?? "" }, set: { incident.period = $0.isEmpty ? nil : $0 }))
                editableRow("Student", text: Binding(get: { incident.studentName ?? "" }, set: { incident.studentName = $0.isEmpty ? nil : $0 }))
                editableRow("Behavior", text: Binding(get: { incident.behavior ?? "" }, set: { incident.behavior = $0.isEmpty ? nil : $0 }))
                editableRow("Action taken", text: Binding(get: { incident.actionTaken ?? "" }, set: { incident.actionTaken = $0.isEmpty ? nil : $0 }))
                editableRow("Parent contact", text: Binding(get: { incident.parentContact ?? "" }, set: { incident.parentContact = $0.isEmpty ? nil : $0 }))
                editableRow("Follow-up", text: Binding(get: { incident.followUp ?? "" }, set: { incident.followUp = $0.isEmpty ? nil : $0 }))
                Stepper("Severity: \(incident.severity)", value: $incident.severity, in: 1...5)
            }

            Section("Formatted summary") {
                TextEditor(text: $incident.formattedSummary)
                    .frame(minHeight: 160)
            }

            Section("Original transcript") {
                Text(incident.rawTranscript)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Section {
                Button {
                    showShowAdmin = true
                } label: {
                    Label("Show to admin (read-only)", systemImage: "person.crop.rectangle.stack")
                }
                Button {
                    exportSheet = ExportSheetData(incidents: [incident])
                } label: {
                    Label("Print or share…", systemImage: "square.and.arrow.up")
                }
                Button(role: .destructive) {
                    context.delete(incident)
                    ExportService.recordAudit(action: .deleted, count: 1, details: "Deleted incident from detail view.", in: context)
                    dismiss()
                } label: {
                    Label("Delete incident", systemImage: "trash")
                }
            }
        }
        .navigationTitle(incident.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { try? context.save() }
        .sheet(item: $exportSheet) { data in
            ExportView(incidents: data.incidents) { }
        }
        .sheet(isPresented: $showShowAdmin) {
            ShowAdminView(incident: incident)
        }
    }

    @ViewBuilder
    private func editableRow(_ label: String, text: Binding<String>) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            TextField(label, text: text)
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct ShowAdminView: View {
    let incident: Incident
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(incident.displayTitle)
                        .font(.title.bold())
                    Text(Incident.dateTimeFormatter.string(from: incident.createdAt))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Divider()
                    Text(incident.formattedSummary.isEmpty ? incident.rawTranscript : incident.formattedSummary)
                        .font(.body)
                        .textSelection(.enabled)
                }
                .padding()
            }
            .navigationTitle("Admin View")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
