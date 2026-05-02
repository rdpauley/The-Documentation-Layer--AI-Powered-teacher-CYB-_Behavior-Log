import Foundation
import SwiftData

enum AuditAction: String, Codable, CaseIterable {
    case exportedPDF = "Exported PDF"
    case shared = "Shared"
    case printed = "Printed"
    case deleted = "Deleted"
    case purged = "Auto-purged"
}

@Model
final class AuditLogEntry {
    var id: UUID = UUID()
    var timestamp: Date = Date()
    var actionRaw: String = AuditAction.exportedPDF.rawValue
    var incidentCount: Int = 0
    var details: String = ""

    init(
        id: UUID = UUID(),
        timestamp: Date = Date(),
        action: AuditAction,
        incidentCount: Int,
        details: String = ""
    ) {
        self.id = id
        self.timestamp = timestamp
        self.actionRaw = action.rawValue
        self.incidentCount = incidentCount
        self.details = details
    }

    var action: AuditAction {
        AuditAction(rawValue: actionRaw) ?? .exportedPDF
    }
}
