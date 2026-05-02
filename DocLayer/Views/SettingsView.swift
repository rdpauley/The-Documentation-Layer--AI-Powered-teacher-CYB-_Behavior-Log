import SwiftUI
import SwiftData

struct SettingsView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(SettingsKey.retentionDays) private var retentionDays: Int = DefaultSettings.retentionDays
    @State private var showPurgeConfirm: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Auto-purge") {
                    Stepper(value: $retentionDays, in: DefaultSettings.minRetentionDays...DefaultSettings.maxRetentionDays, step: 7) {
                        VStack(alignment: .leading) {
                            Text("Keep incidents for \(retentionDays) days")
                            Text("Older entries are deleted automatically next time you open the app.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        Task { await PurgeService.runIfDue(in: context) }
                    } label: {
                        Label("Run purge now", systemImage: "clock.arrow.circlepath")
                    }
                }

                Section("Privacy posture") {
                    privacyRow("Data storage", value: "On this device only")
                    privacyRow("Speech recognition", value: "On-device")
                    privacyRow("AI formatting", value: "On-device")
                    privacyRow("Auto-export", value: "Never")
                    privacyRow("Cloud sync", value: "None")
                }

                Section("Export history") {
                    NavigationLink {
                        AuditLogView()
                    } label: {
                        Label("View export & deletion log", systemImage: "list.bullet.clipboard")
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showPurgeConfirm = true
                    } label: {
                        Label("Delete all incidents", systemImage: "trash")
                    }
                }

                Section("About") {
                    Text("Documentation Layer keeps every note on your phone. Nothing is uploaded, synced, or shared without you tapping Print or Share yourself.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .alert("Delete all incidents?", isPresented: $showPurgeConfirm) {
                Button("Cancel", role: .cancel) { }
                Button("Delete all", role: .destructive) {
                    PurgeService.purgeAll(in: context)
                }
            } message: {
                Text("This permanently removes every incident from this device. Audit log is preserved.")
            }
        }
    }

    private func privacyRow(_ label: String, value: String) -> some View {
        HStack {
            Text(label)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
                .font(.callout)
        }
    }
}

#Preview {
    SettingsView()
        .modelContainer(for: [Incident.self, AuditLogEntry.self], inMemory: true)
}
