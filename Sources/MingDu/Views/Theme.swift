import AppKit
import SwiftUI

extension Color {
    static let mistBlue = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.59, green: 0.73, blue: 0.88, alpha: 1)
            : NSColor(srgbRed: 0.27, green: 0.46, blue: 0.68, alpha: 1)
    })
}
