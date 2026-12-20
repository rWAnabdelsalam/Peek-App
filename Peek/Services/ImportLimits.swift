import Foundation

/// Limits for untrusted files. Anything larger is refused with a clear message.
nonisolated enum ImportLimits {
    static let maxFileBytes = 25 * 1024 * 1024
    static let maxPDFPages = 40
    static let maxImages = 12
    static let maxPeekFileBytes = 1024 * 1024
}

/// Errors shown to the user when a file can't be imported.
nonisolated enum ImportError: LocalizedError, Equatable {
    case tooLarge
    case tooManyPages(Int)
    case tooManyImages(Int)
    case unreadable
    case noText
    case unsupportedType

    var errorDescription: String? {
        switch self {
        case .tooLarge:
            String(localized: "This file is larger than 25 MB. Try a smaller PDF or a photo.")
        case .tooManyPages(let count):
            String(localized: "This PDF has \(count) pages. Peek reads up to 40.")
        case .tooManyImages(let count):
            String(localized: "You chose \(count) photos. Peek reads up to 12 for one program.")
        case .unreadable:
            String(localized: "Peek couldn't open this file.")
        case .noText:
            String(localized: "Peek couldn't find any text. Try a sharper, well-lit photo.")
        case .unsupportedType:
            String(localized: "Peek can open PDFs, images and .peek files.")
        }
    }
}
