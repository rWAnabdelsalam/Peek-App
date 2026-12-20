import SwiftUI

/// The Peek wordmark from the logo, as a vector. Tinted to fit its background, never mirrored.
struct PeekMark: View {
    var color: Color = .brandYellow

    var body: some View {
        Image(.peekWordmark)
            .resizable()
            .renderingMode(.template)
            .scaledToFit()
            .foregroundStyle(color)
            .accessibilityLabel(Text(verbatim: "Peek"))
    }
}

#if DEBUG
#Preview { PeekMark().frame(width: 120).padding().background(Color.brandBlue) }
#endif
