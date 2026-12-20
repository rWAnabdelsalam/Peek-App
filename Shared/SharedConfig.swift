import Foundation

/// Values shared by the app and the widget extension.
nonisolated enum SharedConfig {
    /// The App Group both targets use, read from each target's Info.plist so it follows `PEEK_BUNDLE_PREFIX`.
    static var appGroupID: String? {
        Bundle.main.object(forInfoDictionaryKey: "PeekAppGroupID") as? String
    }

    /// The shared container, or `nil` when the App Group is not provisioned.
    static var containerURL: URL? {
        guard let appGroupID else { return nil }
        return FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID)
    }
}
