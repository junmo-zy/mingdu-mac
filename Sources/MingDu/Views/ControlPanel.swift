import AppKit
import SwiftUI

private struct Readout: View {
    @ObservedObject var state: Brightness
    let id: String
    let name: String
    var large = false
    var body: some View {
        let value = state.levels[id] ?? 100
        Button { state.adjust(id, 100) } label: {
            Text("\(value)%")
                .font(.system(size: large ? 16 : 12, weight: large ? .semibold : .medium, design: .rounded).monospacedDigit())
                .foregroundStyle(large || value < 100 ? Color.primary : .secondary)
                .lineLimit(1).minimumScaleFactor(0.85)
                .frame(width: large ? 47 : 38, height: 21, alignment: .trailing).contentShape(Rectangle())
        }
        .buttonStyle(.plain).help("点按恢复至 100%")
        .accessibilityLabel("恢复" + name + "亮度")
    }
}

private struct LevelSlider: View {
    @ObservedObject var state: Brightness
    let id: String
    let name: String
    var body: some View {
        Slider(value: Binding(get: { Double(state.levels[id] ?? 100) },
                              set: { state.adjust(id, Int($0.rounded())) }), in: 10...100)
            .tint(state.paused ? Color.gray : Color.mistBlue).controlSize(.small)
            .frame(height: 19).accessibilityLabel(Text(name + "亮度"))
            .accessibilityValue(Text("\(state.levels[id] ?? 100)%"))
    }
}

private struct PrivacyEye: View {
    let name: String
    let active: Bool
    let hint: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "eye").font(.system(size: 13, weight: .medium))
                .foregroundStyle(active ? Color(nsColor: .systemBlue) : Color.secondary)
                .frame(width: 28, height: 22).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name + "隐私屏")
        .accessibilityValue(active ? "已开启" : "已关闭")
        .help(active ? "解除" + name + "的遮挡" : hint)
    }
}

private struct DisplayControl: View {
    @ObservedObject var state: Brightness
    let screen: Monitor
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 3) {
                if state.monitors.count <= 2 {
                    Image(systemName: "display").font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.secondary).accessibilityHidden(true)
                }
                Text(screen.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
                PrivacyEye(name: screen.name, active: state.privateDisplays.contains(screen.id),
                           hint: "遮住整块显示器") {
                    state.toggleDisplayPrivacy(for: screen.id)
                }
                Readout(state: state, id: screen.id, name: screen.name, large: true)
            }
            HStack(spacing: 5) {
                if screen.primary { Text("主屏").fixedSize() }
                Text(screen.model).lineLimit(1).truncationMode(.middle)
            }.font(.system(size: 11)).foregroundStyle(.secondary)
            LevelSlider(state: state, id: screen.id, name: screen.name).padding(.top, 3)
        }
        .padding(.horizontal, 12).padding(.vertical, 11)
        .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
        .overlay { RoundedRectangle(cornerRadius: 13).strokeBorder(.primary.opacity(0.055)) }
    }
}

struct ControlPanel: View {
    @ObservedObject var state: Brightness
    private let rowHeight: CGFloat = 51
    private var rows: [ApplicationRow] {
        state.apps.filter { $0.matches(state.search) }
    }
    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "sun.max.fill").font(.system(size: 19, weight: .medium))
                .foregroundStyle(Color.mistBlue).accessibilityHidden(true)
            Text("明度").font(.system(size: 17, weight: .semibold))
            Spacer()
            Button { state.showingSettings = true } label: {
                Image(systemName: "gearshape").font(.system(size: 15, weight: .medium))
                    .frame(width: 28, height: 27).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("设置").help("设置与排序")
                .keyboardShortcut(",", modifiers: .command)
            Button { state.paused.toggle() } label: {
                HStack(spacing: 5) {
                    Image(systemName: state.paused ? "play.fill" : "pause.fill").font(.system(size: 10))
                    Text(state.paused ? "继续调光" : "暂停调光").font(.system(size: 12, weight: .medium))
                }
                .padding(.horizontal, 11).frame(height: 27)
                .background(state.paused ? Color.mistBlue.opacity(0.20) : Color.primary.opacity(0.055), in: Capsule())
            }.buttonStyle(.plain).help("暂停或继续调光，不影响隐私屏")
        }
    }
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField("搜索应用", text: $state.search).textFieldStyle(.plain).font(.system(size: 12))
            if !state.search.isEmpty {
                Button { state.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                    .buttonStyle(.plain).accessibilityLabel("清空搜索")
            }
        }
        .padding(.horizontal, 10).frame(width: 155, height: 27)
        .background(.primary.opacity(0.055), in: Capsule())
    }
    private func appRow(_ row: ApplicationRow) -> some View {
        HStack(spacing: 11) {
            if let icon = row.icon {
                Image(nsImage: icon).resizable().frame(width: 32, height: 32).accessibilityHidden(true)
            } else { Image(systemName: "app").frame(width: 32) }
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 6) {
                    Text(row.title).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle)
                    if row.front {
                        Text("当前").font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary).fixedSize()
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(.primary.opacity(0.06), in: Capsule())
                    }
                    Spacer(minLength: 2)
                    PrivacyEye(name: row.title, active: state.privateApps.contains(row.id),
                               hint: "遮住" + row.title + "的所有普通窗口，仍可点击和输入") {
                        state.togglePrivacy(for: row.id)
                    }
                    Readout(state: state, id: row.id, name: row.title)
                }.frame(height: 22)
                LevelSlider(state: state, id: row.id, name: row.title)
            }
        }.frame(height: rowHeight)
    }
    private var applications: some View {
        let results = rows
        return VStack(spacing: 7) {
            HStack(spacing: 6) {
                Text("应用亮度与隐私").font(.headline)
                Text("\(results.count)").font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                Spacer()
                searchField
            }
            ThinScroll(contentHeight: CGFloat(results.count) * rowHeight) {
                VStack(spacing: 0) {
                    ForEach(results) { appRow($0) }
                }
            }
            .frame(height: 5 * rowHeight)
            .id(state.search)
            .padding(.horizontal, -10)
            .overlay {
                if results.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.title2)
                        Text("没有匹配的运行中应用").font(.callout)
                    }.foregroundStyle(.secondary)
                }
            }
        }
    }
    private var footer: some View {
        HStack(spacing: 6) {
            Button { state.reset() } label: {
                Label("还原亮度", systemImage: "arrow.counterclockwise").frame(height: 26)
            }.buttonStyle(.plain).disabled(state.levels.isEmpty)
                .help("还原所有亮度，不影响隐私屏")
            Spacer()
            Button { state.clearPrivacy() } label: {
                Label("解除全部遮挡", systemImage: "eye.slash").frame(height: 26)
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).help("关闭所有显示器和应用的隐私屏，包括未运行的应用")
            Spacer()
            Button { NSApp.terminate(nil) } label: {
                Image(systemName: "power").frame(width: 26, height: 26).contentShape(Rectangle())
            }.buttonStyle(.plain).help("退出明度，同时撤掉调光和隐私屏").accessibilityLabel("退出明度")
        }.font(.system(size: 12))
    }
    var body: some View {
        if state.showingSettings {
            SettingsPage(state: state)
        } else {
            dashboard
        }
    }

    private var dashboard: some View {
        VStack(spacing: 0) {
            header.padding(.bottom, 14)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: min(2, max(1, state.monitors.count))), spacing: 10) {
                ForEach(state.orderedMonitors) { DisplayControl(state: state, screen: $0) }
            }.help("软件调光，100% 为显示器原有亮度")
            applications.padding(.top, 17)
            Divider().padding(.top, 9).padding(.bottom, 7)
            footer
        }
        .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 10)
        .frame(width: 366).fixedSize(horizontal: false, vertical: true)
    }
}
