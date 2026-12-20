import Foundation

nonisolated enum ConfidencePolicy {
    /// Lines read with less OCR confidence than this mark their sessions "Check this".
    static let checkThreshold = 0.5
}
