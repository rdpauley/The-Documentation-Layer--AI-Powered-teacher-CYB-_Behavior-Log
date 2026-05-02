import SwiftUI
import SwiftData

struct RecordView: View {
    @Environment(\.modelContext) private var context
    @State private var recognizer = SpeechRecognizer()
    @State private var manualText: String = ""
    @State private var isFormatting: Bool = false
    @State private var savedConfirmation: Bool = false
    @State private var showAlert: String?

    private let formatter = IncidentFormatterFactory.make()

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Spacer(minLength: 0)

                Button(action: toggleRecording) {
                    ZStack {
                        Circle()
                            .fill(recognizer.isRecording ? Color.red : Color.accentColor)
                            .frame(width: 180, height: 180)
                            .shadow(radius: recognizer.isRecording ? 14 : 6)
                            .scaleEffect(recognizer.isRecording ? 1.05 : 1.0)
                            .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: recognizer.isRecording)
                        Image(systemName: recognizer.isRecording ? "stop.fill" : "mic.fill")
                            .font(.system(size: 64, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                .accessibilityLabel(recognizer.isRecording ? "Stop recording" : "Start recording")

                Text(recognizer.isRecording ? "Listening… tap to stop" : "Tap to record an incident")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                if let lastError = recognizer.lastError {
                    Text(lastError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }

                ScrollView {
                    let displayed = recognizer.transcript.isEmpty ? manualText : recognizer.transcript
                    if !displayed.isEmpty {
                        Text(displayed)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
                            .padding(.horizontal)
                    }
                }
                .frame(maxHeight: 180)

                if !recognizer.isRecording && (!recognizer.transcript.isEmpty || !manualText.isEmpty) {
                    HStack(spacing: 12) {
                        Button(role: .destructive) {
                            recognizer = SpeechRecognizer()
                            manualText = ""
                        } label: {
                            Label("Discard", systemImage: "trash")
                        }
                        .buttonStyle(.bordered)

                        Button {
                            Task { await save() }
                        } label: {
                            if isFormatting {
                                ProgressView()
                            } else {
                                Label("Save incident", systemImage: "square.and.arrow.down")
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(isFormatting)
                    }
                }

                NavigationLink {
                    ManualEntryView { text in
                        manualText = text
                    }
                } label: {
                    Label("Type instead", systemImage: "keyboard")
                        .font(.subheadline)
                }
                .padding(.top, 4)

                Spacer(minLength: 0)
            }
            .padding(.vertical)
            .navigationTitle("Documentation Layer")
            .navigationBarTitleDisplayMode(.inline)
            .alert("Saved", isPresented: $savedConfirmation) {
                Button("OK") { }
            } message: {
                Text("Incident saved on this device.")
            }
            .alert("Error", isPresented: .constant(showAlert != nil)) {
                Button("OK") { showAlert = nil }
            } message: {
                Text(showAlert ?? "")
            }
        }
    }

    private func toggleRecording() {
        if recognizer.isRecording {
            recognizer.stop()
        } else {
            Task { await recognizer.start() }
        }
    }

    private func save() async {
        let raw = recognizer.transcript.isEmpty ? manualText : recognizer.transcript
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        isFormatting = true
        let now = Date()
        let formatted = await formatter.format(raw, capturedAt: now)
        isFormatting = false

        let incident = Incident(
            createdAt: now,
            rawTranscript: raw,
            formattedSummary: formatted.summary,
            period: formatted.period,
            studentName: formatted.studentName,
            behavior: formatted.behavior,
            actionTaken: formatted.actionTaken,
            parentContact: formatted.parentContact,
            followUp: formatted.followUp,
            severity: formatted.severity
        )
        context.insert(incident)
        do {
            try context.save()
            recognizer = SpeechRecognizer()
            manualText = ""
            savedConfirmation = true
        } catch {
            showAlert = "Could not save: \(error.localizedDescription)"
        }
    }
}

private struct ManualEntryView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text: String = ""
    let onSave: (String) -> Void

    var body: some View {
        Form {
            Section("Type the incident") {
                TextEditor(text: $text)
                    .frame(minHeight: 220)
            }
        }
        .navigationTitle("Type Incident")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Use") {
                    onSave(text)
                    dismiss()
                }
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }
}

#Preview {
    RecordView()
        .modelContainer(for: [Incident.self, AuditLogEntry.self], inMemory: true)
}
