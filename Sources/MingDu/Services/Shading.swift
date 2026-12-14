import AppKit

enum WindowEffect: Equatable {
    case dim(opacity: CGFloat)
    case privacy
}

final class Shading {
    private var displays: [String: ShadePanel] = [:]
    private var curtains: [String: ShadePanel] = [:]
    var revealDisplay: ((String) -> Void)?
    private var windows: [String: ShadePanel] = [:]
    private var screens: [Monitor] = []
    private var targets: [pid_t: WindowEffect] = [:]
    private var trackingPrivacy = false
    private var timer: Timer?
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    func update(_ monitors: [Monitor], displayLevels: [String: Int], privateDisplays: Set<String>,
                processes: [pid_t: WindowEffect]) {
        screens = monitors
        targets = processes
        trackingPrivacy = processes.values.contains(.privacy)
        for (id, panel) in displays where !monitors.contains(where: { $0.id == id }) {
            panel.orderOut(nil)
            displays[id] = nil
        }
        for screen in screens {
            if privateDisplays.contains(screen.id) {
                let panel = curtains[screen.id] ?? ShadePanel.curtain(frame: screen.frame) { [weak self] in
                    self?.revealDisplay?(screen.id)
                }
                if panel.frame != screen.frame { panel.setFrame(screen.frame, display: true) }
                if !panel.isVisible { panel.orderFrontRegardless() }
                curtains[screen.id] = panel
            }
            let value = displayLevels[screen.id] ?? 100
            if value >= 100 {
                displays.removeValue(forKey: screen.id)?.orderOut(nil)
                continue
            }
            let panel = displays[screen.id] ?? ShadePanel(frame: screen.frame, level: NSWindow.Level.mainMenu.rawValue - 1)
            if panel.frame != screen.frame { panel.setFrame(screen.frame, display: true) }
            panel.surface.patches = [Patch(rect: CGRect(origin: .zero, size: screen.frame.size), effect: .dim(opacity: 1), radius: 0)]
            panel.alphaValue = 1 - CGFloat(value) / 100
            if !panel.isVisible { panel.orderFrontRegardless() }
            displays[screen.id] = panel
        }
        timer?.invalidate()
        timer = nil
        refresh()
        // Restore underlying brightness and app masks before revealing a display.
        let covered = privateDisplays.intersection(screens.map(\.id))
        for id in curtains.keys where !covered.contains(id) {
            curtains.removeValue(forKey: id)?.orderOut(nil)
        }
        if !targets.isEmpty { schedule() }
    }

    private func schedule() {
        let fast = trackingPrivacy || NSEvent.pressedMouseButtons & 1 != 0
        let timer = Timer(timeInterval: fast ? 1/30.0 : 0.12, repeats: false) { [weak self] _ in
            guard let self, !self.targets.isEmpty else { return }
            self.refresh()
            self.schedule()
        }
        timer.tolerance = fast ? 0.003 : 0.02
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    static func toLocal(_ rect: CGRect, top: CGFloat, screen: CGRect) -> CGRect {
        CGRect(x: rect.minX - screen.minX, y: top - rect.maxY - screen.minY, width: rect.width, height: rect.height)
    }

    private static func window(_ w: [String: Any]) -> (pid: pid_t, rect: CGRect)? {
        guard let pid = w["kCGWindowOwnerPID"] as? Int32,
              let layer = w["kCGWindowLayer"] as? Int, (0...4).contains(layer),
              (w["kCGWindowAlpha"] as? Double ?? 1) > 0.01,
              let raw = w["kCGWindowBounds"] as? NSDictionary,
              let rect = CGRect(dictionaryRepresentation: raw as CFDictionary),
              rect.width >= 2, rect.height >= 2 else { return nil }
        return (pid, rect)
    }

    private static func visibleWindows() -> [(pid: pid_t, rect: CGRect)]? {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
        return info?.compactMap(window)
    }

    static func visibleWindowOwners() -> Set<pid_t> {
        Set((visibleWindows() ?? []).map(\.pid))
    }

    static func patches(for info: [(pid: pid_t, rect: CGRect)], targets: [pid_t: WindowEffect],
                        top: CGFloat, screen: CGRect) -> [Patch] {
        var result: [Patch] = []
        let bounds = CGRect(origin: .zero, size: screen.size)
        var affected = CGRect.null
        for (pid, rect) in info.reversed() {
            let local = toLocal(rect, top: top, screen: screen)
            guard bounds.intersects(local) else { continue }
            let effect = targets[pid]
            if effect != nil { affected = affected.union(local) }
            guard affected.intersects(local) else { continue }
            // Cover private windows to the very edge, including square corners.
            let square = effect == .privacy || local.contains(bounds)
            let radius: CGFloat = square ? 0 : min(12, min(rect.width, rect.height) / 2)
            result.append(Patch(rect: local, effect: effect ?? .dim(opacity: 0), radius: radius))
        }
        return result
    }

    func refresh() {
        guard !targets.isEmpty, let top = NSScreen.screens.first?.frame.maxY else {
            for p in windows.values { p.orderOut(nil) }
            windows.removeAll()
            return
        }
        // Preserve the last mask if WindowServer temporarily cannot provide a list.
        guard let info = Self.visibleWindows()?.filter({ $0.pid != ownPID }) else { return }
        var active = Set<String>()
        for screen in screens {
            let patches = Self.patches(for: info, targets: targets, top: top, screen: screen.frame)
            guard !patches.isEmpty else { continue }
            active.insert(screen.id)
            let panel = windows[screen.id] ?? ShadePanel(frame: screen.frame, level: 5)
            if panel.frame != screen.frame { panel.setFrame(screen.frame, display: true) }
            panel.surface.patches = patches
            if !panel.isVisible { panel.orderFrontRegardless() }
            windows[screen.id] = panel
        }
        for (id, panel) in windows where !active.contains(id) {
            panel.orderOut(nil)
            windows[id] = nil
        }
    }

    var panelCount: Int { displays.count + windows.count + curtains.count }
    var clickThrough: Bool {
        curtains.isEmpty && (Array(displays.values) + Array(windows.values)).allSatisfy {
            $0.ignoresMouseEvents && !$0.canBecomeKey
        }
    }
}
