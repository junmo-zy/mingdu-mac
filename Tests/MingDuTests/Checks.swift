import AppKit
import ServiceManagement
import SwiftUI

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
        Patch(rect: box, opacity: 0.7, radius: 0),
        Patch(rect: box.insetBy(dx: 10, dy: 10), opacity: 0.3, radius: 0),
        Patch(rect: box.insetBy(dx: 25, dy: 25), opacity: 0, radius: 0)
    ])
    let pixels = bitmap.data!.assumingMemoryBound(to: UInt8.self)
    func alpha(_ x: Int) -> Int { Int(pixels[50 * 400 + 4 * x + 3]) }
    precondition(abs(alpha(5) - 179) <= 1 && abs(alpha(15) - 77) <= 1 && alpha(50) == 0)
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
