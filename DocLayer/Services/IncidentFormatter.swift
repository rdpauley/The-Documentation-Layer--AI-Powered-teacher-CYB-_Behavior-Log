import Foundation

struct FormattedIncident {
    var summary: String
    var period: String?
    var studentName: String?
    var behavior: String?
    var actionTaken: String?
    var parentContact: String?
    var followUp: String?
    var severity: Int
}

protocol IncidentFormatting {
    func format(_ raw: String, capturedAt: Date) async -> FormattedIncident
}

enum IncidentFormatterFactory {
    static func make() -> IncidentFormatting {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), FoundationModelFormatter.isModelAvailable {
            return FoundationModelFormatter()
        }
        #endif
        return HeuristicFormatter()
    }
}

struct HeuristicFormatter: IncidentFormatting {
    func format(_ raw: String, capturedAt: Date) async -> FormattedIncident {
        let lower = raw.lowercased()

        let period = Self.firstMatch(in: raw, pattern: #"(?i)\bperiod\s+(\d{1,2}|one|two|three|four|five|six|seven|eight|nine|ten)\b"#)
            .map { "Period \($0.replacingOccurrences(of: "period", with: "", options: .caseInsensitive).trimmingCharacters(in: .whitespaces))" }

        let studentName = Self.detectName(in: raw)

        let behavior = Self.behaviorKeywords.first(where: { lower.contains($0) })

        let actionTaken: String? = {
            for marker in ["sent to", "called", "wrote up", "removed from", "assigned", "warned", "redirected"] {
                if let range = lower.range(of: marker) {
                    let snippet = raw[range.lowerBound...].prefix(80)
                    return String(snippet).trimmingCharacters(in: .whitespacesAndNewlines)
                }
            }
            return nil
        }()

        let parentContact: String? = {
            if lower.contains("parent") || lower.contains("guardian") || lower.contains("mom") || lower.contains("dad") {
                if lower.contains("email") { return "Parent contacted via email" }
                if lower.contains("call") || lower.contains("phone") { return "Parent contacted by phone" }
                if lower.contains("text") || lower.contains("sms") { return "Parent contacted by text" }
                return "Parent contact mentioned"
            }
            return nil
        }()

        let severity: Int = {
            for (keyword, score) in Self.severityKeywords {
                if lower.contains(keyword) { return score }
            }
            return 1
        }()

        let summary = Self.buildSummary(
            capturedAt: capturedAt,
            period: period,
            student: studentName,
            behavior: behavior,
            action: actionTaken,
            parent: parentContact,
            raw: raw
        )

        return FormattedIncident(
            summary: summary,
            period: period,
            studentName: studentName,
            behavior: behavior,
            actionTaken: actionTaken,
            parentContact: parentContact,
            followUp: nil,
            severity: severity
        )
    }

    private static let behaviorKeywords = [
        "threw", "hit", "punched", "kicked", "pushed", "shoved",
        "cursed", "yelled", "screamed", "swore", "disrupted",
        "refused", "left class", "walked out", "destroyed", "vandalized",
        "bullied", "threatened", "fought", "stole"
    ]

    private static let severityKeywords: [(String, Int)] = [
        ("weapon", 5), ("threat", 4), ("threw a chair", 4), ("fight", 4), ("blood", 5),
        ("punch", 3), ("kick", 3), ("slur", 4), ("bullied", 3),
        ("curse", 2), ("yelled", 2), ("disrupt", 2),
        ("refused", 1)
    ]

    private static func detectName(in text: String) -> String? {
        let words = text.split(separator: " ")
        for w in words {
            let s = String(w).trimmingCharacters(in: .punctuationCharacters)
            guard s.count >= 3, s.count <= 20 else { continue }
            guard let first = s.first, first.isUppercase else { continue }
            let lowered = s.lowercased()
            if Self.commonWords.contains(lowered) { continue }
            return s
        }
        return nil
    }

    private static let commonWords: Set<String> = [
        "period", "the", "today", "yesterday", "this", "that",
        "monday", "tuesday", "wednesday", "thursday", "friday",
        "january", "february", "march", "april", "may", "june",
        "july", "august", "september", "october", "november", "december",
        "marcus", "i", "he", "she", "they"
    ]

    private static func firstMatch(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range), match.numberOfRanges > 0 else { return nil }
        guard let r = Range(match.range, in: text) else { return nil }
        return String(text[r])
    }

    private static func buildSummary(
        capturedAt: Date,
        period: String?,
        student: String?,
        behavior: String?,
        action: String?,
        parent: String?,
        raw: String
    ) -> String {
        var lines: [String] = []
        lines.append("Date/Time: \(Incident.dateTimeFormatter.string(from: capturedAt))")
        if let period { lines.append("Period: \(period)") }
        if let student { lines.append("Student: \(student)") }
        if let behavior { lines.append("Behavior: \(behavior)") }
        if let action { lines.append("Action taken: \(action)") }
        if let parent { lines.append("Parent contact: \(parent)") }
        lines.append("")
        lines.append("Original note:")
        lines.append(raw)
        return lines.joined(separator: "\n")
    }
}

#if canImport(FoundationModels)
import FoundationModels

@available(iOS 26.0, *)
struct FoundationModelFormatter: IncidentFormatting {
    static var isModelAvailable: Bool {
        SystemLanguageModel.default.availability == .available
    }

    func format(_ raw: String, capturedAt: Date) async -> FormattedIncident {
        let prompt = """
        You are formatting a teacher's spoken incident note into a defensible classroom-incident record.
        Extract these fields if present (otherwise leave blank):
        - period (e.g., "Period 3")
        - student (single name if mentioned)
        - behavior (one short phrase, e.g., "threw a chair")
        - action_taken (what the teacher did)
        - parent_contact (how/when parents were contacted)
        - severity (1=minor, 2=disruptive, 3=physical, 4=dangerous, 5=weapon/serious harm)
        - summary (2–4 sentence neutral, factual paragraph suitable for an admin to read)

        Captured at: \(Incident.dateTimeFormatter.string(from: capturedAt))
        Teacher said: "\(raw)"

        Return JSON only with keys: period, student, behavior, action_taken, parent_contact, severity, summary.
        Use null for missing string fields. Severity is an integer 1-5.
        """

        do {
            let session = LanguageModelSession()
            let response = try await session.respond(to: prompt)
            let text = response.content
            if let parsed = Self.parse(json: text, raw: raw, capturedAt: capturedAt) {
                return parsed
            }
        } catch {
        }
        return await HeuristicFormatter().format(raw, capturedAt: capturedAt)
    }

    private static func parse(json: String, raw: String, capturedAt: Date) -> FormattedIncident? {
        guard let start = json.firstIndex(of: "{"), let end = json.lastIndex(of: "}") else { return nil }
        let slice = String(json[start...end])
        guard let data = slice.data(using: .utf8) else { return nil }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }

        let period = (obj["period"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let student = (obj["student"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let behavior = (obj["behavior"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let action = (obj["action_taken"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let parent = (obj["parent_contact"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        let severity = (obj["severity"] as? Int) ?? ((obj["severity"] as? NSNumber)?.intValue ?? 1)
        let summary = (obj["summary"] as? String) ?? raw

        let fullSummary = """
        \(summary)

        — Captured \(Incident.dateTimeFormatter.string(from: capturedAt)) —
        Original note:
        \(raw)
        """

        return FormattedIncident(
            summary: fullSummary,
            period: period,
            studentName: student,
            behavior: behavior,
            actionTaken: action,
            parentContact: parent,
            followUp: nil,
            severity: max(1, min(5, severity))
        )
    }
}
#endif
