import AppKit
import SwiftUI

/// Imperator brand tokens. Section 2.6 of the Imperator apps brandbook: every
/// app defines this enum, and `brand` is the one colour that may never be
/// substituted by `Color.accentColor`, which falls back to macOS blue.
enum AppColors {
    static let brand = Color(red: 0xa0 / 255.0, green: 0x18 / 255.0, blue: 0x18 / 255.0)
    static let popoverBackground = Color.black.opacity(0.15)
}

extension View {
    func expandTapTarget() -> some View {
        contentShape(Rectangle())
    }
}

/// Brandbook 7.1: full opacity at rest, 0.7 only while pressed. No hover state
/// anywhere: no tint, no dimming, no animation.
struct PressedButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.primary)
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1.0) : 0.4)
    }
}

/// Brandbook 7.2: a switch, tinted brand red, at 0.55 scale with no frame. The
/// label sits on the left and the switch on the right, scaled from its trailing
/// edge so the drawn switch lands on the row's padding, and the row is held to
/// 16pt so its band has the same 12pt as every other.
struct BrandToggle: View {
    let title: String
    @Binding var isOn: Bool
    var help: String?

    init(_ title: String, isOn: Binding<Bool>, help: String? = nil) {
        self.title = title
        self._isOn = isOn
        self.help = help
    }

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 13))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Toggle(title, isOn: $isOn)
                .toggleStyle(.switch)
                .scaleEffect(0.55, anchor: .trailing)
                .tint(AppColors.brand)
                .labelsHidden()
        }
        .frame(height: 16)
        .expandTapTarget()
        .help(help ?? "")
    }
}

