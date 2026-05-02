import Foundation
import SwiftUI

enum SettingsKey {
    static let retentionDays = "retentionDays"
    static let lastPurgeRun = "lastPurgeRun"
}

struct DefaultSettings {
    static let retentionDays: Int = 60
    static let minRetentionDays: Int = 7
    static let maxRetentionDays: Int = 365
}

@propertyWrapper
struct RetentionDays: DynamicProperty {
    @AppStorage(SettingsKey.retentionDays) private var stored: Int = DefaultSettings.retentionDays
    var wrappedValue: Int {
        get { stored }
        nonmutating set { stored = newValue }
    }
    var projectedValue: Binding<Int> {
        Binding(get: { stored }, set: { stored = $0 })
    }
}
