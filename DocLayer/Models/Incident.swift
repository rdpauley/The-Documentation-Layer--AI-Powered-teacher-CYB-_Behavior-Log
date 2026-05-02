import Foundation
import SwiftData

@Model
final class Incident {
    var id: UUID = UUID()
    var createdAt: Date = Date()
    var rawTranscript: String = ""
    var formattedSummary: String = ""
    var period: String?
    var studentName: String?
    var behavior: String?
    var actionTaken: String?
    var parentContact: String?
    var followUp: String?
    var severity: Int = 1

    init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        rawTranscript: String,
        formattedSummary: String = "",
        period: String? = nil,
        studentName: String? = nil,
        behavior: String? = nil,
        actionTaken: String? = nil,
        parentContact: String? = nil,
        followUp: String? = nil,
        severity: Int = 1
    ) {
        self.id = id
        self.createdAt = createdAt
        self.rawTranscript = rawTranscript
        self.formattedSummary = formattedSummary
        self.period = period
        self.studentName = studentName
        self.behavior = behavior
        self.actionTaken = actionTaken
        self.parentContact = parentContact
        self.followUp = followUp
        self.severity = severity
    }
}

extension Incident {
    var displayTitle: String {
        if let studentName, !studentName.isEmpty {
            return studentName
        }
        return "Incident at \(Self.timeFormatter.string(from: createdAt))"
    }

    var displaySubtitle: String {
        var parts: [String] = []
        if let period, !period.isEmpty { parts.append(period) }
        if let behavior, !behavior.isEmpty { parts.append(behavior) }
        return parts.joined(separator: " — ")
    }

    static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .none
        f.timeStyle = .short
        return f
    }()

    static let dateTimeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()
}
