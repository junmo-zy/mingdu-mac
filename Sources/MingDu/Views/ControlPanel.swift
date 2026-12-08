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
                .frame(minWidth: 38, minHeight: 21, alignment: .trailing).contentShape(Rectangle())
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

private struct DisplayControl: View {
    @ObservedObject var state: Brightness
    let screen: Monitor
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "display").font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
                Text(screen.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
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
            }.buttonStyle(.plain).help("暂时恢复所有亮度，保留当前设置")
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
            VStack(spacing: 0) {
                HStack(spacing: 6) {
                    Text(row.title).font(.system(size: 13, weight: .medium)).lineLimit(1).truncationMode(.middle)
                    if row.front {
                        Text("当前").font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.secondary).fixedSize()
                            .padding(.horizontal, 5).padding(.vertical, 1)
                            .background(.primary.opacity(0.06), in: Capsule())
                    }
                    Spacer(minLength: 2)
                    Readout(state: state, id: row.id, name: row.title)
                }
                LevelSlider(state: state, id: row.id, name: row.title)
            }
        }.frame(height: rowHeight)
    }
    private var applications: some View {
        let results = rows
        return VStack(spacing: 7) {
            HStack(spacing: 6) {
                Text("应用亮度").font(.headline)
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
                Label("全部还原", systemImage: "arrow.counterclockwise").frame(height: 26)
            }.buttonStyle(.plain).disabled(state.levels.isEmpty)
            Spacer()
            Text(state.paused ? "已暂停，调整即继续" : "点百分比还原单项").font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button { NSApp.terminate(nil) } label: {
                Image(systemName: "power").frame(width: 26, height: 26).contentShape(Rectangle())
            }.buttonStyle(.plain).help("退出明度").accessibilityLabel("退出明度")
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
