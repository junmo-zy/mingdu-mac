import AppKit
import SwiftUI

private final class TopAlignedDocument: NSView {
    override var isFlipped: Bool { true }
}

private final class Indicator: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.labelColor.withAlphaComponent(0.4).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 1, yRadius: 1).fill()
    }
}

final class AppScrollView: NSScrollView {
    private let thumb = Indicator()
    private var lastPosition: CGFloat = 0
    private var hide: DispatchWorkItem?
    var indicatorVisible: Bool { thumb.alphaValue > 0 }
    override var isFlipped: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        drawsBackground = false
        borderType = .noBorder
        scrollerStyle = .overlay
        hasVerticalScroller = false
        hasHorizontalScroller = false
        horizontalScrollElasticity = .none
        automaticallyAdjustsContentInsets = false
        documentView = TopAlignedDocument()
        thumb.alphaValue = 0
        thumb.setAccessibilityElement(false)
        addSubview(thumb, positioned: .above, relativeTo: contentView)
    }
    required init?(coder: NSCoder) { return nil }

    static func indicatorFrame(offset: CGFloat, viewport: CGFloat, content: CGFloat) -> CGRect? {
        guard content > viewport, viewport > 0 else { return nil }
        let height = min(viewport, max(20, viewport * viewport / content))
        let fraction = min(1, max(0, offset / (content - viewport)))
        return CGRect(x: 0, y: (viewport - height) * fraction, width: 2, height: height)
    }

    override func reflectScrolledClipView(_ clip: NSClipView) {
        super.reflectScrolledClipView(clip)
        guard let doc = documentView, thumb.superview != nil else { return }
        let y = clip.bounds.minY
        guard var rect = Self.indicatorFrame(offset: y, viewport: clip.bounds.height, content: doc.frame.height) else {
            lastPosition = 0
            thumb.alphaValue = 0
            return
        }
        rect.origin.x = bounds.width - 3
        thumb.frame = rect
        guard abs(y - lastPosition) > 0.25 else { return }
        lastPosition = y
        hide?.cancel()
        thumb.layer?.removeAllAnimations()
        thumb.alphaValue = 1
        let action = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup { group in
                group.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.18
                self?.thumb.animator().alphaValue = 0
            }
        }
        hide = action
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: action)
    }

    override func layout() {
        super.layout()
        if let doc = documentView, doc.frame.width != contentSize.width {
            doc.setFrameSize(NSSize(width: contentSize.width, height: doc.frame.height))
        }
    }
}

struct ThinScroll<Content: View>: NSViewRepresentable {
    let contentHeight: CGFloat
    @ViewBuilder let content: () -> Content

    func makeNSView(context: Context) -> AppScrollView {
        let scroll = AppScrollView(frame: .zero)
        let host = NSHostingView(rootView: content().padding(.horizontal, 10))
        host.sizingOptions = []
        host.autoresizingMask = [.width, .height]
        scroll.documentView?.addSubview(host)
        return scroll
    }

    func updateNSView(_ scroll: AppScrollView, context: Context) {
        guard let doc = scroll.documentView else { return }
        let root = content().padding(.horizontal, 10)
        updateHost(doc.subviews.first, with: root)
        doc.setFrameSize(NSSize(width: scroll.contentSize.width, height: contentHeight))
        doc.subviews.first?.frame = doc.bounds
    }

    private func updateHost<V: View>(_ host: NSView?, with root: V) {
        (host as? NSHostingView<V>)?.rootView = root
    }
}
