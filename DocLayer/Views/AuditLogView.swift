import SwiftUI
import SwiftData

struct AuditLogView: View {
    @Query(sort: \AuditLogEntry.timestamp, order: .reverse) private var entries: [AuditLogEntry]

    var body: some View {
        Group {
            if entries.isEmpty {
                ContentUnavailableView(
                    "No exports yet",
                    systemImage: "list.bullet.clipboard",
                    description: Text("When you print, share, or delete incidents, you'll see a timestamped record here.")
                )
            } else {
                List(entries) { entry in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(entry.action.rawValue).font(.headline)
                            Spacer()
                            Text("\(entry.incidentCount)")
                                .font(.caption.monospacedDigit())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(.thinMaterial, in: Capsule())
                        }
                        Text(Incident.dateTimeFormatter.string(from: entry.timestamp))
                            .font(.caption).foregroundStyle(.secondary)
                        if !entry.details.isEmpty {
                            Text(entry.details).font(.callout)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Export Log")
    }
}
