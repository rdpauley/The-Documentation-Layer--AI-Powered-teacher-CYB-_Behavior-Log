import Foundation
import SwiftData

enum PurgeService {
    @MainActor
    static func runIfDue(in context: ModelContext) async {
        let defaults = UserDefaults.standard
        let retentionDays = defaults.integer(forKey: SettingsKey.retentionDays).nonZero ?? DefaultSettings.retentionDays
        let lastRun = defaults.object(forKey: SettingsKey.lastPurgeRun) as? Date
        if let lastRun, Date().timeIntervalSince(lastRun) < 60 * 60 * 12 { return }

        let cutoff = Calendar.current.date(byAdding: .day, value: -retentionDays, to: Date()) ?? Date.distantPast
        var fetch = FetchDescriptor<Incident>(predicate: #Predicate { $0.createdAt < cutoff })
        fetch.fetchLimit = 5000

        guard let stale = try? context.fetch(fetch), !stale.isEmpty else {
            defaults.set(Date(), forKey: SettingsKey.lastPurgeRun)
            return
        }

        let count = stale.count
        for incident in stale {
            context.delete(incident)
        }
        let entry = AuditLogEntry(
            action: .purged,
            incidentCount: count,
            details: "Auto-purged \(count) incident\(count == 1 ? "" : "s") older than \(retentionDays) days."
        )
        context.insert(entry)
        try? context.save()
        defaults.set(Date(), forKey: SettingsKey.lastPurgeRun)
    }

    @MainActor
    static func purgeAll(in context: ModelContext) {
        let fetch = FetchDescriptor<Incident>()
        guard let all = try? context.fetch(fetch), !all.isEmpty else { return }
        let count = all.count
        for incident in all { context.delete(incident) }
        let entry = AuditLogEntry(
            action: .deleted,
            incidentCount: count,
            details: "Manually deleted all \(count) incidents."
        )
        context.insert(entry)
        try? context.save()
    }
}

private extension Int {
    var nonZero: Int? { self == 0 ? nil : self }
}
