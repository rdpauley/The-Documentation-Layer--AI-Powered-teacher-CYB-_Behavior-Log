import Foundation
import UIKit
import PDFKit
import SwiftData

enum ExportService {
    static func generatePDF(for incidents: [Incident]) -> Data {
        let pageRect = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect)

        return renderer.pdfData { context in
            let margin: CGFloat = 50
            let textRect = pageRect.insetBy(dx: margin, dy: margin)

            let titleFont = UIFont.boldSystemFont(ofSize: 18)
            let headerFont = UIFont.boldSystemFont(ofSize: 13)
            let bodyFont = UIFont.systemFont(ofSize: 11)
            let footFont = UIFont.italicSystemFont(ofSize: 9)

            context.beginPage()
            var y = textRect.minY

            let title = "Documentation Layer — Incident Records"
            title.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: titleFont])
            y += 24

            let exportLine = "Exported \(Incident.dateTimeFormatter.string(from: Date())) · \(incidents.count) incident\(incidents.count == 1 ? "" : "s")"
            exportLine.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: footFont, .foregroundColor: UIColor.darkGray])
            y += 22

            for (idx, incident) in incidents.enumerated() {
                if y > textRect.maxY - 120 {
                    context.beginPage()
                    y = textRect.minY
                }

                let header = "Incident #\(idx + 1) — \(Incident.dateTimeFormatter.string(from: incident.createdAt))"
                header.draw(at: CGPoint(x: margin, y: y), withAttributes: [.font: headerFont])
                y += 18

                let body = incident.formattedSummary.isEmpty ? incident.rawTranscript : incident.formattedSummary
                let attrs: [NSAttributedString.Key: Any] = [.font: bodyFont]
                let bodyRect = CGRect(x: margin, y: y, width: textRect.width, height: textRect.maxY - y)
                let attributed = NSAttributedString(string: body, attributes: attrs)
                let bounding = attributed.boundingRect(with: CGSize(width: bodyRect.width, height: .greatestFiniteMagnitude), options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
                attributed.draw(in: CGRect(x: margin, y: y, width: bodyRect.width, height: ceil(bounding.height)))
                y += ceil(bounding.height) + 16

                let sep = UIBezierPath()
                sep.move(to: CGPoint(x: margin, y: y))
                sep.addLine(to: CGPoint(x: pageRect.width - margin, y: y))
                UIColor.lightGray.setStroke()
                sep.lineWidth = 0.5
                sep.stroke()
                y += 12
            }

            let footer = "Generated on-device by Documentation Layer. No data was transmitted to any server."
            footer.draw(at: CGPoint(x: margin, y: pageRect.height - margin), withAttributes: [.font: footFont, .foregroundColor: UIColor.gray])
        }
    }

    static func writeToTempFile(pdf: Data, suggestedName: String? = nil) throws -> URL {
        let stamp = ISO8601DateFormatter.filename.string(from: Date())
        let name = suggestedName ?? "DocLayer-Incidents-\(stamp).pdf"
        let url = URL.temporaryDirectory.appendingPathComponent(name)
        try pdf.write(to: url, options: .atomic)
        return url
    }

    @MainActor
    static func presentPrint(pdf: Data) {
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = "Documentation Layer Incidents"

        let controller = UIPrintInteractionController.shared
        controller.printInfo = info
        controller.printingItem = pdf
        controller.present(animated: true) { _, _, _ in }
    }

    static func recordAudit(action: AuditAction, count: Int, details: String, in context: ModelContext) {
        let entry = AuditLogEntry(action: action, incidentCount: count, details: details)
        context.insert(entry)
        try? context.save()
    }
}

private extension ISO8601DateFormatter {
    static let filename: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withYear, .withMonth, .withDay, .withDashSeparatorInDate]
        return f
    }()
}
