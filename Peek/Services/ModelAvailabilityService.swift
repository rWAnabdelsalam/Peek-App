import Foundation
import FoundationModels

/// Whether Apple's on-device model can be used right now, and why not.
nonisolated enum ModelStatus: Equatable, Sendable {
    case available
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unknown
}

/// Checks on-device model availability. Behind a protocol so previews and tests can fake it.
protocol ModelAvailabilityChecking: Sendable {
    func status() -> ModelStatus
    /// True if the model supports the language, for example Arabic (`"ar"`).
    func supports(languageCode: String) -> Bool
}

/// Reads `SystemLanguageModel.default`.
struct ModelAvailabilityService: ModelAvailabilityChecking {
    func status() -> ModelStatus {
        switch SystemLanguageModel.default.availability {
        case .available: .available
        case .unavailable(.deviceNotEligible): .deviceNotEligible
        case .unavailable(.appleIntelligenceNotEnabled): .appleIntelligenceNotEnabled
        case .unavailable(.modelNotReady): .modelNotReady
        case .unavailable: .unknown
        }
    }

    func supports(languageCode: String) -> Bool {
        SystemLanguageModel.default.supportedLanguages.contains { $0.languageCode?.identifier == languageCode }
    }
}

/// A fixed answer, for previews, UI tests and unit tests.
struct FakeModelAvailability: ModelAvailabilityChecking {
    var fixed: ModelStatus = .available
    var languages: Set<String> = ["en"]
    func status() -> ModelStatus { fixed }
    func supports(languageCode: String) -> Bool { languages.contains(languageCode) }
}
