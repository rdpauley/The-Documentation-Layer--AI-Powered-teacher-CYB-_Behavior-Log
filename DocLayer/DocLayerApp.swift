import SwiftUI
import SwiftData

@main
struct DocLayerApp: App {
    let container: ModelContainer

    init() {
        do {
            let schema = Schema([Incident.self, AuditLogEntry.self])
            let config = ModelConfiguration(
                schema: schema,
                isStoredInMemoryOnly: false,
                allowsSave: true,
                cloudKitDatabase: .none
            )
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .task {
                    await PurgeService.runIfDue(in: container.mainContext)
                }
        }
        .modelContainer(container)
    }
}
