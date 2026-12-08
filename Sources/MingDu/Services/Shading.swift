import AppKit

final class Shading {
    private var displays: [String: ShadePanel] = [:]
    private var windows: [String: ShadePanel] = [:]
    private var screens: [Monitor] = []
    private var targets: [pid_t: Int] = [:]
    private var timer: Timer?
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    func update(_ monitors: [Monitor], displayLevels: [String: Int], processes: [pid_t: Int]) {
        screens = monitors
        targets = processes
        for (id, panel) in displays where !monitors.contains(where: { $0.id == id }) {
            panel.orderOut(nil)
            displays[id] = nil
        }
        for screen in screens {
            let value = displayLevels[screen.id] ?? 100
            if value >= 100 {
                displays.removeValue(forKey: screen.id)?.orderOut(nil)
                continue
            }
            let panel = displays[screen.id] ?? ShadePanel(frame: screen.frame, level: NSWindow.Level.mainMenu.rawValue - 1)
            if panel.frame != screen.frame { panel.setFrame(screen.frame, display: true) }
            panel.surface.patches = [Patch(rect: CGRect(origin: .zero, size: screen.frame.size), opacity: 1, radius: 0)]
            panel.alphaValue = 1 - CGFloat(value) / 100
            if !panel.isVisible { panel.orderFrontRegardless() }
            displays[screen.id] = panel
        }
        timer?.invalidate()
        timer = nil
        refresh()
        if !targets.isEmpty { schedule() }
    }

    private func schedule() {
        let moving = NSEvent.pressedMouseButtons & 1 != 0
        let timer = Timer(timeInterval: moving ? 1/30.0 : 0.12, repeats: false) { [weak self] _ in
            guard let self, !self.targets.isEmpty else { return }
            self.refresh()
            self.schedule()
        }
        timer.tolerance = moving ? 0.003 : 0.02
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

    private static func visibleWindows() -> [(pid: pid_t, rect: CGRect)] {
        let info = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return info.compactMap(window)
    }

    static func visibleWindowOwners() -> Set<pid_t> {
        Set(visibleWindows().map(\.pid))
    }

    func refresh() {
        guard !targets.isEmpty, let top = NSScreen.screens.first?.frame.maxY else {
            for p in windows.values { p.orderOut(nil) }
            windows.removeAll()
            return
        }
        let info = Self.visibleWindows()
        var active = Set<String>()
        for screen in screens {
            var patches: [Patch] = []
            let bounds = CGRect(origin: .zero, size: screen.frame.size)
            var affected = CGRect.null
            for (pid, rect) in info.reversed() where pid != ownPID {
                let local = Self.toLocal(rect, top: top, screen: screen.frame)
                guard bounds.intersects(local) else { continue }
                let opacity = 1 - CGFloat(targets[pid] ?? 100) / 100
                if opacity > 0 { affected = affected.union(local) }
                guard affected.intersects(local) else { continue }
                // WindowServer exposes bounds but not another app's exact corner mask.
                let corner: CGFloat = local.contains(bounds) ? 0 : min(12, min(rect.width, rect.height) / 2)
                patches.append(Patch(rect: local, opacity: opacity, radius: corner))
            }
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

    var panelCount: Int { displays.count + windows.count }
    var clickThrough: Bool { (Array(displays.values) + Array(windows.values)).allSatisfy { $0.ignoresMouseEvents && !$0.canBecomeKey } }
}
