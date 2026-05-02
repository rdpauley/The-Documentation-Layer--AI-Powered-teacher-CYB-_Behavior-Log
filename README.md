# Documentation Layer — iOS app

A teacher's incident-recall + CYA tool. Voice-first. Everything stays on the phone.

## Architecture (locked)

- **All data on-device.** SwiftData store in the app sandbox. No backend, no sync.
- **No auto-export.** PDFs are only generated when the teacher taps Print or Share.
- **On-device transcription.** `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`.
- **On-device formatting.** Apple's `FoundationModels` framework (iOS 26+) when available, with a heuristic fallback for unsupported devices.
- **No network code.** App Transport Security blocks arbitrary loads; no `URLSession` calls in the codebase.
- **Audit log.** Every Print / Share / Delete / Auto-purge event is recorded locally so the teacher can prove what left the device and when.

## Project layout

```
project.yml                         XcodeGen config
DocLayer/
  DocLayerApp.swift                 App entry — sets up SwiftData container, runs purge on launch
  ContentView.swift                 Root TabView
  Models/
    Incident.swift                  SwiftData @Model — captured note + structured fields
    AuditLogEntry.swift             SwiftData @Model — local export/delete history
  Services/
    SpeechRecognizer.swift          On-device speech-to-text (SFSpeechRecognizer)
    IncidentFormatter.swift         FoundationModels formatter + heuristic fallback
    ExportService.swift             PDFKit-based PDF generation, AirPrint, audit logging
    PurgeService.swift              Retention-window auto-purge
    AppSettings.swift               Retention-days config
  Views/
    RecordView.swift                Big record button + live transcript + Save
    IncidentListView.swift          History with multi-select export
    IncidentDetailView.swift        Edit fields, Show-to-admin, Print/Share, Delete
    ExportView.swift                Manual export sheet (Print / Share)
    SettingsView.swift              Retention, privacy posture, purge controls
    AuditLogView.swift              Local export/deletion history
  Resources/
    Info.plist                      Permissions strings (mic, speech) + ATS lockdown
    DocLayer.entitlements           Empty — no special entitlements needed
```

## How to open and run

1. `xcodegen generate` (already run)
2. Open `DocLayer.xcodeproj` in Xcode.
3. First launch will likely prompt: **"Download iOS Platform Support"** — accept it. Xcode 26 ships with the iOS SDK files but downloads the device/simulator support component on first use. (CLI builds fail until this is done; the GUI handles it transparently.)
4. Pick an iPhone simulator from the destination menu (or a real device).
5. Press ⌘R.

## Known limitations / next steps

- **No app icon yet.** Add an `Assets.xcassets` with `AppIcon.appiconset` before TestFlight.
- **`FoundationModels` requires Apple Intelligence-capable devices** (iPhone 15 Pro+). Older devices get the heuristic formatter, which extracts period / student / behavior / parent-contact via keyword matching. Quality is much lower; consider a more thoughtful fallback or refusing to operate.
- **Severity color coding** is rule-based (gray → yellow → orange → red → purple). Designer review needed.
- **Export PDF** is a single-column text dump. Add a header logo, signature line, and per-incident page breaks before serious "show this to admin" use.
- **Locale** is hard-coded to `en-US` in `SpeechRecognizer.init`. For Spanish-speaking teachers, expose a setting.
- **Background recording** isn't enabled (no audio background mode). The teacher must keep the app foregrounded while recording.

## Privacy posture sanity checklist

- [ ] No `URLSession`, `NWConnection`, `CFStream` or other network APIs in source. (Verified: `grep -r URLSession DocLayer` → 0 hits.)
- [ ] `NSAppTransportSecurity` denies arbitrary and local loads in `Info.plist`.
- [ ] `SFSpeechAudioBufferRecognitionRequest.requiresOnDeviceRecognition = true` (in `SpeechRecognizer.swift`).
- [ ] SwiftData `ModelConfiguration` uses `cloudKitDatabase: .none` (in `DocLayerApp.swift`).
- [ ] No CloudKit, no iCloud Drive, no Document Provider Extension.

## Verification

- All Swift sources type-check cleanly against iOS 26.4 SDK (`swiftc -typecheck` exit 0).
- Full Xcode build verified via Xcode GUI (after platform support download).
