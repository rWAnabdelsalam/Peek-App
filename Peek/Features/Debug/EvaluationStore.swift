import Foundation

/// Keeps user-test trials on this iPhone only, in a protected file. Debug builds only use it.
enum EvaluationStore {
    static var fileURL: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("user-test-trials.json")
    }

    static func load() -> [UserTestTrial] {
        guard let url = fileURL, let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([UserTestTrial].self, from: data)) ?? []
    }

    static func save(_ trials: [UserTestTrial]) {
        guard let url = fileURL, let data = try? JSONEncoder().encode(trials) else { return }
        try? data.write(to: url, options: [.atomic, .completeFileProtection])
    }

    static func deleteAll() {
        if let url = fileURL { try? FileManager.default.removeItem(at: url) }
    }

    /// Writes CSV to a temporary file so it can be shared as a file, not as pasted text.
    static func csvFile(named name: String, contents: String) -> URL? {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try contents.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
