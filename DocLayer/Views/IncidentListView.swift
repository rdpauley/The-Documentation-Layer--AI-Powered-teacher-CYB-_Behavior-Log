import SwiftUI
import SwiftData

struct IncidentListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Incident.createdAt, order: .reverse) private var incidents: [Incident]
    @State private var selectedForExport: Set<PersistentIdentifier> = []
    @State private var isSelecting: Bool = false
    @State private var exportSheet: ExportSheetData?

    var body: some View {
        NavigationStack {
            Group {
                if incidents.isEmpty {
                    ContentUnavailableView(
                        "No incidents yet",
                        systemImage: "doc.text",
                        description: Text("Tap the Record tab to capture your first incident.")
                    )
                } else {
                    List(selection: isSelecting ? $selectedForExport : .constant([])) {
                        ForEach(incidents) { incident in
                            NavigationLink(value: incident) {
                                IncidentRow(incident: incident)
                            }
                            .tag(incident.persistentModelID)
                        }
                        .onDelete(perform: delete)
                    }
                    .environment(\.editMode, .constant(isSelecting ? .active : .inactive))
                }
            }
            .navigationTitle("Incident Log")
            .navigationDestination(for: Incident.self) { incident in
                IncidentDetailView(incident: incident)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button(isSelecting ? "Cancel selection" : "Select to export") {
                            isSelecting.toggle()
                            if !isSelecting { selectedForExport.removeAll() }
                        }
                        Button("Export all…") {
                            exportSheet = ExportSheetData(incidents: incidents)
                        }
                        .disabled(incidents.isEmpty)
                        NavigationLink("View export history") {
                            AuditLogView()
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                if isSelecting {
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            let chosen = incidents.filter { selectedForExport.contains($0.persistentModelID) }
                            if !chosen.isEmpty {
                                exportSheet = ExportSheetData(incidents: chosen)
                            }
                        } label: {
                            Label("Export selected (\(selectedForExport.count))", systemImage: "square.and.arrow.up")
                        }
                        .disabled(selectedForExport.isEmpty)
                    }
                }
            }
            .sheet(item: $exportSheet) { data in
                ExportView(incidents: data.incidents) {
                    isSelecting = false
                    selectedForExport.removeAll()
                }
            }
        }
    }

    private func delete(at offsets: IndexSet) {
        let toDelete = offsets.map { incidents[$0] }
        for incident in toDelete { context.delete(incident) }
        ExportService.recordAudit(
            action: .deleted,
            count: toDelete.count,
            details: "Manually deleted \(toDelete.count) incident\(toDelete.count == 1 ? "" : "s") from list.",
            in: context
        )
    }
}

private struct IncidentRow: View {
    let incident: Incident

    var body: some View {
        HStack(alignment: .top) {
            severityDot
                .padding(.top, 6)
            VStack(alignment: .leading, spacing: 4) {
                Text(incident.displayTitle).font(.headline)
                if !incident.displaySubtitle.isEmpty {
                    Text(incident.displaySubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Text(Incident.dateTimeFormatter.string(from: incident.createdAt))
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.vertical, 4)
    }

    private var severityDot: some View {
        Circle()
            .fill(color(for: incident.severity))
            .frame(width: 10, height: 10)
    }

    private func color(for severity: Int) -> Color {
        switch severity {
        case 5: return .purple
        case 4: return .red
        case 3: return .orange
        case 2: return .yellow
        default: return .gray
        }
    }
}

struct ExportSheetData: Identifiable {
    let id = UUID()
    let incidents: [Incident]
}

#Preview {
    IncidentListView()
        .modelContainer(for: [Incident.self, AuditLogEntry.self], inMemory: true)
}
