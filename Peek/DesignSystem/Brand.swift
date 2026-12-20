import SwiftUI

// Brand colors (`.brandBlue`, `.brandYellow`, `.brandDeep`) come from the asset catalog as generated symbols.
// Each has light, dark and high-contrast variants, sampled from the app icon.

/// Typography used across Peek. Times use rounded, monospaced digits so countdowns don't jitter.
enum PeekFont {
    static let bigTime = Font.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit()
    static let time = Font.system(.title3, design: .rounded).weight(.semibold).monospacedDigit()
    static let room = Font.system(.headline, design: .rounded)
    static let cardTitle = Font.title2.weight(.bold)
}

/// Spacing and corner radii. The large radius echoes the rounded door frame in the icon.
enum PeekMetrics {
    static let cardRadius: CGFloat = 28
    static let smallRadius: CGFloat = 16
    static let padding: CGFloat = 20
}
