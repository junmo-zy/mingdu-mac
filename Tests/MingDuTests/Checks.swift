import AppKit
import ServiceManagement
import SwiftUI

private func checkDisplayPrivacy(_ preferences: UserDefaults) {
    // Small offscreen frames exercise real panels without blanking the user's desktop.
    let screens = (0...1).map { index in
        Monitor(id: "test-display-\(index)", name: "屏幕", model: "测试",
                frame: CGRect(x: -20000 + index * 320, y: -20000, width: 320, height: 180),
                primary: index == 0)
    }
    var connected = screens
    let state = Brightness(defaults: preferences, connected: { connected })
    let left = screens[0].id, right = screens[1].id
    let app = "local.example.private"
    state.togglePrivacy(for: app)
    state.adjust(left, 60)
    state.toggleDisplayPrivacy(for: left)
    state.toggleDisplayPrivacy(for: right)
    state.adjust(left, 35)
    precondition(state.overlayCount == 3 && state.privateDisplays == [left, right])
    state.paused = true
    precondition(state.overlayCount == 2 && !state.clickThrough)
    state.reversedDisplays = true
    let curtain = NSApp.windows.compactMap { $0 as? ShadePanel }.first {
        $0.isVisible && $0.frame == screens[0].frame && !$0.ignoresMouseEvents
    }!
    precondition(curtain.isOpaque && !curtain.canBecomeKey && curtain.level.rawValue > NSWindow.Level.statusBar.rawValue)
    for clicks in 1...2 {
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(with: type, location: CGPoint(x: 30, y: 40), modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: curtain.windowNumber,
                context: nil, eventNumber: 1, clickCount: clicks, pressure: 1)!
            curtain.sendEvent(event)
        }
        precondition(state.privateDisplays.contains(left) == (clicks == 1))
    }
    precondition(state.privateDisplays == [right] && state.privateApps == [app] && state.paused)
    state.paused = false
    precondition(state.levels[left] == 35 && state.overlayCount == 2)
    state.reset()
    precondition(state.overlayCount == 1 && state.privateDisplays == [right])
    connected.removeLast()
    state.refresh()
    precondition(state.overlayCount == 0 && state.privateDisplays == [right])
    let restored = Brightness(defaults: preferences, connected: { screens })
    precondition(restored.orderedMonitors.first?.id == right && restored.overlayCount == 1)
    precondition(restored.privateDisplays == [right] && restored.privateApps == [app])
    restored.clearPrivacy()
    restored.reversedDisplays = false
    precondition(!restored.hasPrivacy && restored.overlayCount == 0 && restored.clickThrough)
    precondition(!Brightness(defaults: preferences, connected: { screens }).hasPrivacy)
    print("PASS: independent display curtains, double-click, pause, levels, disconnect, reorder, restore and clear")
}

func checks() throws {
    let login = LoginItem()
    login.refresh()
    precondition(login.status == SMAppService.mainApp.status)
    print("Login item status:", login.status.rawValue)
    let top = AppScrollView.indicatorFrame(offset: -15, viewport: 255, content: 510)!
    let bottom = AppScrollView.indicatorFrame(offset: 300, viewport: 255, content: 510)!
    precondition(top.width == 2 && top.minY == 0 && top.height == 127.5 && bottom.maxY == 255)
    precondition(AppScrollView.indicatorFrame(offset: 0, viewport: 255, content: 255) == nil)
    precondition(AppScrollView.indicatorFrame(offset: 0, viewport: 255, content: 51) == nil)
    let list = AppScrollView(frame: NSRect(x: 0, y: 0, width: 350, height: 255))
    list.documentView?.setFrameSize(NSSize(width: 350, height: 510))
    list.layoutSubtreeIfNeeded()
    precondition(!list.indicatorVisible && !list.hasVerticalScroller && list.contentSize.width == 350)
    for y in [32, 80] {
        list.contentView.scroll(to: CGPoint(x: 0, y: y))
        list.reflectScrolledClipView(list.contentView)
        RunLoop.main.run(until: Date().addingTimeInterval(0.35))
        precondition(list.indicatorVisible)
    }
    RunLoop.main.run(until: Date().addingTimeInterval(0.5))
    precondition(!list.indicatorVisible)
    print("PASS: 2pt thumb, no overflow, bounce, continued scrolling and auto-hide")
    let key = "local.mingdu.check." + UUID().uuidString
    let preferences = UserDefaults(suiteName: key)!
    defer { preferences.removePersistentDomain(forName: key) }
    let state = Brightness(defaults: preferences)
    precondition(!state.monitors.isEmpty)
    let ids = state.monitors.map(\.id)
    precondition(Set(ids).count == ids.count)
    print("monitors", state.monitors.map { $0.name + " " + $0.model }, "apps", state.apps.count)
    let tool = URL(fileURLWithPath: "/Tools/Emulator")
    let fallback = ApplicationRow.identifier(bundle: nil, executable: tool)!
    precondition(ApplicationRow.identifier(bundle: "com.example.app", executable: tool) == "com.example.app")
    precondition(fallback == ApplicationRow.identifier(bundle: "", executable: tool))
    precondition(fallback != ApplicationRow.identifier(bundle: nil, executable: URL(fileURLWithPath: "/Other/Emulator")))
    precondition(ApplicationRow(id: fallback, title: "Emulator", icon: nil, front: false).matches("emul"))
    for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular && app.bundleIdentifier == nil && app.processIdentifier != ProcessInfo.processInfo.processIdentifier {
        guard let id = ApplicationRow.identifier(bundle: nil, executable: app.executableURL ?? app.bundleURL) else { continue }
        precondition(state.apps.contains { $0.id == id })
    }
    print("PASS: unbundled applications, distinct executable paths, name search")
    let sample = ["Bravo", "Charlie", "Alpha"].map {
        ApplicationRow(id: $0, title: $0, icon: nil, front: $0 == "Bravo")
    }
    var order = AppOrder(["Charlie", "Bravo", "Alpha"])
    precondition(order.sorted(sample, mode: .current, levels: ["Charlie": 45]).map(\.id) == ["Bravo", "Charlie", "Alpha"])
    precondition(order.sorted(sample, mode: .name, levels: [:]).map(\.id) == ["Alpha", "Bravo", "Charlie"])
    order.record(["Alpha", "Charlie"])
    precondition(order.sorted(sample, mode: .manual, levels: [:]).map(\.id) == ["Alpha", "Bravo", "Charlie"])
    order.record(["Alpha", "Charlie", "Delta"])
    precondition(order.saved == ["Alpha", "Bravo", "Charlie", "Delta"])
    precondition(!state.moveApp("missing", to: 0))
    if state.apps.count > 1 {
        let prior = state.apps.map(\.id)
        precondition(!state.moveApp(prior[0], to: -1))
        precondition(state.moveApp(prior.last!, to: 0))
        let expected = [prior.last!] + Array(prior.dropLast())
        precondition(state.apps.map(\.id) == expected && state.sortMode == .manual)
        state.reversedDisplays = true
        let restored = Brightness(defaults: preferences)
        precondition(restored.sortMode == .manual && restored.apps.map(\.id) == expected)
        precondition(restored.orderedMonitors.map(\.id) == Array(ids.reversed()))
        state.selectSort(.name)
        state.selectSort(.manual)
        state.reset()
        precondition(state.apps.map(\.id) == expected && state.reversedDisplays)
        state.reversedDisplays = false
        state.selectSort(.current)
    }
    print("PASS: automatic and manual order, hidden apps, restart, independent display order")
    let other = CGRect(x: -1200, y: 300, width: 1200, height: 900)
    let local = Shading.toLocal(CGRect(x: -70, y: -50, width: 140, height: 300), top: 1000, screen: other)
    precondition(local == CGRect(x: 1130, y: 450, width: 140, height: 300))
    let bitmap = CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
                           space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let box = CGRect(x: 0, y: 0, width: 100, height: 100)
    ShadeView.paint(bitmap, box, [
        Patch(rect: box, effect: .dim(opacity: 0.7), radius: 0),
        Patch(rect: box.insetBy(dx: 10, dy: 10), effect: .dim(opacity: 0.3), radius: 0),
        Patch(rect: box.insetBy(dx: 25, dy: 25), effect: .dim(opacity: 0), radius: 0)
    ])
    let pixels = bitmap.data!.assumingMemoryBound(to: UInt8.self)
    func alpha(_ x: Int) -> Int { Int(pixels[50 * 400 + 4 * x + 3]) }
    precondition(abs(alpha(5) - 179) <= 1 && abs(alpha(15) - 77) <= 1 && alpha(50) == 0)
    // Front to back: two ordinary windows overlap two private windows of the same app.
    let stack: [(pid: pid_t, rect: CGRect)] = [
        (2, CGRect(x: 20, y: 10, width: 30, height: 80)),
        (3, CGRect(x: 55, y: 10, width: 20, height: 80)),
        (1, CGRect(x: 0, y: 0, width: 80, height: 100)),
        (1, CGRect(x: 85, y: 0, width: 40, height: 100))
    ]
    let effects: [pid_t: WindowEffect] = [1: .privacy, 3: .dim(opacity: 0.5)]
    let masks = Shading.patches(for: stack, targets: effects, top: 100, screen: box)
    ShadeView.paint(bitmap, box, masks)
    precondition(pixels[3] == 255 && alpha(5) == 255 && alpha(35) == 0)
    precondition(abs(alpha(65) - 128) <= 1 && alpha(82) == 0 && alpha(95) == 255)
    let adjacent = box.offsetBy(dx: 100, dy: 0)
    let across = Shading.patches(for: stack, targets: effects, top: 100, screen: adjacent)
    ShadeView.paint(bitmap, box, across)
    precondition(alpha(0) == 255 && alpha(24) == 255 && alpha(25) == 0)
    let first = "local.example.private", second = "local.example.other"
    state.adjust(first, 40)
    state.togglePrivacy(for: first)
    state.togglePrivacy(for: second)
    state.paused = true
    precondition(state.effect(for: first) == .privacy && state.effect(for: second) == .privacy)
    state.togglePrivacy(for: first)
    precondition(state.paused && state.effect(for: first) == nil && state.effect(for: second) == .privacy)
    state.paused = false
    precondition(state.effect(for: first) == .dim(opacity: 0.6))
    state.reset()
    precondition(Brightness(defaults: preferences).privateApps == [second])
    state.clearPrivacy()
    precondition(state.effect(for: second) == nil && Brightness(defaults: preferences).privateApps.isEmpty)
    print("PASS: opaque privacy, overlap, multiple windows, cross-display, independent pause, reset and persistence")
    checkDisplayPrivacy(preferences)
    state.adjust(ids[0], 99)
    precondition(state.overlayCount == 1 && state.clickThrough)
    if ids.count > 1 {
        state.adjust(ids[1], 98)
        precondition(state.overlayCount == 2 && state.levels[ids[0]] == 99)
    }
    state.paused = true
    precondition(state.overlayCount == 0)
    state.reset()
    if let active = state.apps.first(where: { $0.front }) {
        state.adjust(active.id, 99)
        print("foreground overlay count", state.overlayCount)
        precondition(state.clickThrough)
        state.adjust(active.id, 100)
    }
    state.adjust("local.example.app", 42)
    precondition(Brightness(defaults: preferences).levels["local.example.app"] == 42)
    state.reset()
    precondition(state.levels.isEmpty && state.overlayCount == 0)
    if let index = CommandLine.arguments.firstIndex(of: "--preview") {
        let dir = URL(fileURLWithPath: CommandLine.arguments[index + 1])
        for settings in [false, true] {
          state.showingSettings = settings
          for theme in [NSAppearance.Name.aqua, .darkAqua] {
            let root = ControlPanel(state: state).environment(\.controlActiveState, .key).background(Color(nsColor: .windowBackgroundColor))
            let view = NSHostingView(rootView: root)
            let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 366, height: 550), styleMask: [.borderless], backing: .buffered, defer: false)
            window.appearance = NSAppearance(named: theme)
            window.contentView = view
            let size = view.fittingSize
            window.setContentSize(size)
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
            view.layoutSubtreeIfNeeded()
            view.displayIfNeeded()
            let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
            view.cacheDisplay(in: view.bounds, to: rep)
            try rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent((settings ? "settings-" : "controls-") + theme.rawValue + ".png"))
            print("render", settings, theme.rawValue, size)
          }
        }
    }
    print("PASS: displays, geometry, occlusion, click-through, pause, persist, clear")
}
