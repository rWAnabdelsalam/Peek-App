import SwiftUI

// Colors come from the asset catalog as generated symbols, each with a dark variant:
// `.brandBlue` (hero zones), `.accentSoft` (soft periwinkle fills for chips and highlights),
// `.ink` (text on accentSoft), `.paper` (screen background), `.surface` (cards), `.hairline` (dividers).

/// Typography. Peek uses SF in every language (SF Arabic for Arabic) so both scripts share one voice.
/// Big type comes from text styles so Dynamic Type still scales it.
enum PeekFont {
    static let display = Font.system(.largeTitle, weight: .heavy)
    static let heroTitle = Font.system(.title, weight: .bold)
    static let bigTime = Font.system(.largeTitle, weight: .bold).monospacedDigit()
    static let time = Font.system(.headline, weight: .bold).monospacedDigit()
    static let label = Font.system(.caption, weight: .medium)
    static let value = Font.system(.body, weight: .semibold)
    static let sectionTitle = Font.system(.title3, weight: .bold)
}

/// Spacing and corner radii. The large radius echoes the rounded door frame in the icon.
nonisolated enum PeekMetrics {
    static let heroRadius: CGFloat = 36
    static let cardRadius: CGFloat = 26
    static let smallRadius: CGFloat = 16
    static let padding: CGFloat = 20
    static let gap: CGFloat = 12
}

/// Motion. One spring for everything, so the app moves with one rhythm. Reduce Motion turns it off.
enum PeekMotion {
    static let spring = Animation.snappy(duration: 0.35)

    static func animation(_ reduceMotion: Bool) -> Animation? { reduceMotion ? nil : spring }
}
