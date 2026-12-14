import AppKit

struct Patch: Equatable {
    let rect: CGRect
    let effect: WindowEffect
    let radius: CGFloat
}

// Draw from back to front with copy blending. A normal-brightness window erases
// whatever was behind it, including another window owned by the same process.
final class ShadeView: NSView {
    var revealDisplay: (() -> Void)?
    var patches: [Patch] = [] {
        didSet { if patches != oldValue { needsDisplay = true } }
    }
    override var isOpaque: Bool { revealDisplay != nil }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { revealDisplay != nil }
    override func mouseUp(with event: NSEvent) {
        if event.clickCount == 2 { revealDisplay?() }
    }
    override func accessibilityPerformPress() -> Bool {
        guard let revealDisplay else { return false }
        revealDisplay()
        return true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        if revealDisplay != nil {
            Self.curtainColor.setFill()
            bounds.fill()
            Self.drawPrivacyLabel(in: bounds, context: cg)
            return
        }
        Self.paint(cg, dirtyRect, patches)
    }
    static func paint(_ cg: CGContext, _ dirty: CGRect, _ patches: [Patch]) {
        cg.saveGState()
        cg.clear(dirty)
        cg.setBlendMode(.copy)
        for p in patches where dirty.intersects(p.rect) {
            switch p.effect {
            case .dim(let opacity):
                cg.setFillColor(gray: 0, alpha: opacity)
                cg.addPath(CGPath(roundedRect: p.rect, cornerWidth: p.radius, cornerHeight: p.radius, transform: nil))
                cg.fillPath()
            case .privacy:
                cg.setFillColor(curtainColor.cgColor)
                cg.fill(p.rect.integral)
                if p.rect.width >= 120 && p.rect.height >= 90 {
                    drawPrivacyLabel(in: p.rect, context: cg)
                }
            }
        }
        cg.restoreGState()
    }

    static let curtainColor = NSColor(srgbRed: 0.11, green: 0.14, blue: 0.18, alpha: 1)
    private static let tint = NSColor(srgbRed: 0.68, green: 0.77, blue: 0.87, alpha: 1)
    private static let symbol = NSImage(systemSymbolName: "eye.slash", accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(paletteColors: [tint]))
    private static let caption = NSAttributedString(string: "隐私屏", attributes: [
        .font: NSFont.systemFont(ofSize: 13, weight: .medium), .foregroundColor: tint
    ])

    private static func drawPrivacyLabel(in rect: CGRect, context cg: CGContext) {
        // Paint before subsequent windows cut out their own visible areas.
        cg.saveGState()
        cg.setBlendMode(.normal)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: false)
        symbol?.draw(in: CGRect(x: rect.midX - 16, y: rect.midY, width: 32, height: 26))
        caption.draw(at: CGPoint(x: rect.midX - caption.size().width / 2, y: rect.midY - 24))
        NSGraphicsContext.restoreGraphicsState()
        cg.restoreGState()
    }
}

final class ShadePanel: NSPanel {
    let surface = ShadeView()

    static func curtain(frame: CGRect, reveal: @escaping () -> Void) -> ShadePanel {
        // Above the Dock and menu bar, below the open MingDu popover.
        let panel = ShadePanel(frame: frame, level: NSWindow.Level.popUpMenu.rawValue - 1)
        panel.surface.revealDisplay = reveal
        panel.surface.setAccessibilityElement(true)
        panel.surface.setAccessibilityRole(.button)
        panel.surface.setAccessibilityLabel("解除本屏遮挡")
        panel.backgroundColor = ShadeView.curtainColor
        panel.isOpaque = true
        panel.isMovable = false
        panel.ignoresMouseEvents = false
        return panel
    }

    init(frame: CGRect, level: Int) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary, .canJoinAllApplications]
        self.level = .init(rawValue: level)
        contentView = surface
        setFrame(frame, display: false)
        surface.setAccessibilityElement(false)
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}
