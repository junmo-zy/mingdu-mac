import AppKit

struct Patch: Equatable {
    let rect: CGRect
    let opacity: CGFloat
    let radius: CGFloat
}

// Draw from back to front with copy blending. A normal-brightness window erases
// whatever was behind it, including another window owned by the same process.
final class ShadeView: NSView {
    var patches: [Patch] = [] {
        didSet { if patches != oldValue { needsDisplay = true } }
    }
    override var isOpaque: Bool { false }
    override func draw(_ dirtyRect: NSRect) {
        guard let cg = NSGraphicsContext.current?.cgContext else { return }
        Self.paint(cg, dirtyRect, patches)
    }
    static func paint(_ cg: CGContext, _ dirty: CGRect, _ patches: [Patch]) {
        cg.saveGState()
        cg.clear(dirty)
        cg.setBlendMode(.copy)
        for p in patches where dirty.intersects(p.rect) {
            cg.setFillColor(gray: 0, alpha: p.opacity)
            cg.addPath(CGPath(roundedRect: p.rect, cornerWidth: p.radius, cornerHeight: p.radius, transform: nil))
            cg.fillPath()
        }
        cg.restoreGState()
    }
}

final class ShadePanel: NSPanel {
    let surface = ShadeView()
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
