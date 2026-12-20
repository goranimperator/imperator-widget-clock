import SwiftUI

/// The pen that marks the custom swatch as the editable one: Apple's `pencil` symbol,
/// drawn by the swatch. It was Lucide's `pen`; the Imperator apps use no Lucide (Goran,
/// 2026-12-20). What stays here is its ink, which has to flip with the colour under it.
enum PenIcon {
    /// Black or white, whichever the eye can actually read on `color`.
    ///
    /// Picked by WCAG contrast rather than a brightness threshold. A midtone is
    /// where a threshold guesses wrong, and the swatch row runs from Imperator
    /// Red through Classic White, so it spends most of its range near one.
    static func ink(on color: (red: Double, green: Double, blue: Double)) -> Color {
        let luminance = relativeLuminance(color)
        let blackOnIt = (luminance + 0.05) / 0.05
        let whiteOnIt = 1.05 / (luminance + 0.05)
        return blackOnIt >= whiteOnIt ? .black : .white
    }

    /// WCAG 2.1 relative luminance, sRGB.
    static func relativeLuminance(_ color: (red: Double, green: Double, blue: Double)) -> Double {
        func linear(_ channel: Double) -> Double {
            channel <= 0.03928 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(color.red)
            + 0.7152 * linear(color.green)
            + 0.0722 * linear(color.blue)
    }
}
