import SwiftUI

/// Every button in the panel dips and dims while pressed.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .animation(.smooth(duration: 0.15), value: configuration.isPressed)
    }
}

/// The soft lit edge that makes a frosted capsule read as glass, as on Siri's field.
struct GlassRim: View {
    var body: some View {
        Capsule()
            .strokeBorder(LinearGradient(colors: [.white.opacity(0.3), .white.opacity(0.06), .white.opacity(0.22)],
                                         startPoint: .top, endPoint: .bottom), lineWidth: 1)
            .allowsHitTesting(false)
    }
}

struct FlatButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 30, height: 30)
                .background(.white.opacity(0.1), in: .circle)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .help(label)
        .accessibilityLabel(label)
    }
}

struct SectionTitle: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.8)
            .foregroundStyle(.white)
    }
}
