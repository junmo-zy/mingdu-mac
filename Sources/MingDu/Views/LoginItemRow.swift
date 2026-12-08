import AppKit
import ServiceManagement
import SwiftUI

struct LoginItemRow: View {
    @StateObject private var item = LoginItem()

    var body: some View {
        HStack(spacing: 9) {
            Image(systemName: "power").foregroundStyle(.secondary).frame(width: 17)
                .accessibilityHidden(true)
            Text("登录时自动启动").fontWeight(.medium)
            Spacer()
            if item.status == .requiresApproval || item.errorMessage != nil {
                Button(item.status == .requiresApproval ? "去系统允许" : "打开登录项") {
                    SMAppService.openSystemSettingsLoginItems()
                }
                .buttonStyle(.plain).font(.caption).foregroundStyle(Color.mistBlue)
                .help(item.errorMessage ?? "请在系统设置的登录项中允许明度")
            }
            Toggle("登录时自动启动", isOn: Binding(get: { item.status == .enabled }, set: item.setEnabled))
                .labelsHidden().toggleStyle(.switch).controlSize(.small).tint(Color.mistBlue)
                .help("登录 Mac 后自动在菜单栏运行明度")
        }
        .frame(height: 40)
        .onAppear { item.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            item.refresh()
        }
    }
}
