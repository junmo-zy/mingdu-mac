import AppKit
import SwiftUI

final class MenuController: NSObject, NSApplicationDelegate {
    private let popup = NSPopover()
    private var status: NSStatusItem!
    private var state: Brightness!
    private var pending: DispatchWorkItem?
    private var showingPause: Bool?

    func applicationDidFinishLaunching(_ note: Notification) {
        state = Brightness()
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.target = self
        status.button?.action = #selector(clicked)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        state.statusChanged = { [weak self] in self?.updateIcon() }
        updateIcon()
        popup.behavior = .transient
        popup.animates = false
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(self, selector: #selector(applicationActivated(_:)),
                           name: NSWorkspace.didActivateApplicationNotification, object: nil)
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
                     NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.activeSpaceDidChangeNotification] {
            center.addObserver(self, selector: #selector(refreshSoon), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(refreshSoon),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        if CommandLine.arguments.contains("--show") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { self.show() }
        }
    }

    @objc private func applicationActivated(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        state.refreshPrivacyWindows(for: app.processIdentifier)
    }

    @objc private func refreshSoon() {
        if state.hasPrivacy { state.refresh() }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.state.refresh() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    private func updateIcon() {
        if showingPause != state.paused {
            showingPause = state.paused
            let symbol = state.paused ? "pause.circle" : "sun.max.fill"
            let image = NSImage(systemSymbolName: symbol, accessibilityDescription: "明度")
            image?.isTemplate = true
            status.button?.image = image
        }
        var title = "明度"
        if state.hasPrivacy {
            title += " · 隐私屏已开启（显示器 \(state.privateDisplays.count)，应用 \(state.privateApps.count)）"
        }
        status.button?.toolTip = title + (state.paused ? " · 右键继续调光" : " · 右键暂停调光")
    }

    @objc private func clicked() {
        if NSApp.currentEvent?.type == .rightMouseUp {
            state.paused.toggle()
        } else if popup.isShown {
            popup.performClose(nil)
        } else { show() }
    }

    private func show() {
        guard let button = status.button else { return }
        state.refresh()
        state.search = ""
        state.showingSettings = false
        let host = NSHostingController(rootView: ControlPanel(state: state))
        popup.contentViewController = host
        popup.contentSize = host.view.fittingSize
        NSApp.activate()
        popup.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        host.view.window?.level = .popUpMenu
        host.view.window?.makeKey()
        host.view.window?.makeFirstResponder(nil)
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !popup.isShown { show() }
        return true
    }
}
