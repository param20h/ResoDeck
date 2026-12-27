import SwiftUI

#if os(iOS)
import UIKit
#elseif os(macOS)
import AppKit
#endif

enum ResoDeckPalette {
    static let cream = adaptive(light: 0xFAF7F2, dark: 0x141513)
    static let card = adaptive(light: 0xFFFFFF, dark: 0x1F211E)
    static let cardBorder = adaptive(light: 0xE5E0D8, dark: 0x2F322E)
    static let charcoal = adaptive(light: 0x1E1F1C, dark: 0xF3F1EC)
    static let secondaryInk = adaptive(light: 0x5C5F58, dark: 0xA6A9A2)
    static let sage = adaptive(light: 0x3F6B52, dark: 0x8EC4A3)
    static let sageWash = adaptive(light: 0xE6F0EA, dark: 0x233329)
    static let lavender = adaptive(light: 0xE3DCF1, dark: 0x342D40)
    static let blush = adaptive(light: 0xF5DFDC, dark: 0x3D2B2A)
    static let onAccent = adaptive(light: 0xFFFFFF, dark: 0x141513)

    private static func adaptive(light: UInt32, dark: UInt32) -> Color {
        #if os(iOS)
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: component(hex, shift: 16),
                green: component(hex, shift: 8),
                blue: component(hex, shift: 0),
                alpha: 1
            )
        })
        #elseif os(macOS)
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? dark : light
            return NSColor(
                calibratedRed: component(hex, shift: 16),
                green: component(hex, shift: 8),
                blue: component(hex, shift: 0),
                alpha: 1
            )
        })
        #endif
    }

    private static func component(_ hex: UInt32, shift: UInt32) -> CGFloat {
        CGFloat((hex >> shift) & 0xFF) / 255
    }
}
