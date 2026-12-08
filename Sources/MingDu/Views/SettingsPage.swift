import SwiftUI

struct SettingsPage: View {
    @ObservedObject var state: Brightness
    private let rowHeight: CGFloat = 36

    private var header: some View {
        HStack {
            Button { state.showingSettings = false } label: {
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left").font(.system(size: 14, weight: .semibold))
                    Text("明度")
                }.frame(height: 28).contentShape(Rectangle())
            }.buttonStyle(.plain).help("返回亮度面板").accessibilityLabel("返回亮度面板")
            Spacer()
            Button("完成") { state.showingSettings = false }
                .buttonStyle(.plain).foregroundStyle(Color.mistBlue).fontWeight(.semibold)
                .keyboardShortcut(.return, modifiers: [])
        }
        .overlay { Text("设置").font(.system(size: 16, weight: .semibold)) }
    }

    private var displayOrder: some View {
        HStack(spacing: 9) {
            Image(systemName: "display").foregroundStyle(.secondary)
            Text("显示器顺序").fontWeight(.medium)
            Spacer()
            Text(state.orderedMonitors.map(\.name).joined(separator: "  ·  "))
                .lineLimit(1).foregroundStyle(.secondary)
            Button { state.reversedDisplays.toggle() } label: {
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 13, weight: .semibold))
                    .frame(width: 28, height: 26).contentShape(Rectangle())
                    .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 7))
            }.buttonStyle(.plain).disabled(state.monitors.count < 2)
                .help("切换面板上的显示器顺序").accessibilityLabel("交换显示器卡片位置")
        }
        .frame(height: 41)
    }

    private func moveButton(_ row: ApplicationRow, _ symbol: String, _ label: String, to index: Int) -> some View {
        Button { state.moveApp(row.id, to: index) } label: {
            Image(systemName: symbol).font(.system(size: 12, weight: .medium))
                .frame(width: 28, height: 28).contentShape(Rectangle())
        }.buttonStyle(.plain).help(label).accessibilityLabel(row.title + "，" + label)
            .disabled(!state.apps.indices.contains(index) || state.apps[index].id == row.id)
    }

    private func orderRow(_ row: ApplicationRow, at index: Int) -> some View {
        HStack(spacing: 0) {
            HStack(spacing: 9) {
                Image(systemName: "line.3.horizontal").font(.system(size: 12)).foregroundStyle(.secondary)
                if let icon = row.icon {
                    Image(nsImage: icon).resizable().frame(width: 24, height: 24)
                } else { Image(systemName: "app").frame(width: 24) }
                Text(row.title).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 4)
            }
            .frame(height: rowHeight).contentShape(Rectangle())
            .draggable(row.id) {
                Label(row.title, systemImage: "line.3.horizontal")
                    .padding(8).background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
            }
            .help("拖到目标应用的位置")
            moveButton(row, "arrow.up.to.line", "移到最前", to: 0)
            moveButton(row, "chevron.up", "上移", to: index - 1)
            moveButton(row, "chevron.down", "下移", to: index + 1)
        }
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { ids, _ in
            guard let source = ids.first, let target = state.apps.firstIndex(where: { $0.id == row.id }) else { return false }
            return state.moveApp(source, to: target)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header.padding(.bottom, 13)
            VStack(spacing: 0) {
                LoginItemRow()
                Divider().padding(.leading, 26)
                displayOrder
            }
            .padding(.horizontal, 11)
            .background(.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
            .padding(.bottom, 16)
            HStack {
                Text("应用排序").font(.headline)
                Spacer()
                Text("自动保存").font(.caption).foregroundStyle(.secondary)
            }.padding(.bottom, 8)
            Picker("应用排序", selection: Binding(get: { state.sortMode }, set: state.selectSort)) {
                ForEach(AppSort.allCases, id: \.self) { mode in Text(mode.label).tag(mode) }
            }.labelsHidden().pickerStyle(.segmented).tint(Color.mistBlue)
            Text("拖动应用调整顺序，或点右侧箭头置顶、上移、下移。")
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 10)
            Divider()
            let entries = state.apps
            ThinScroll(contentHeight: CGFloat(entries.count) * rowHeight) {
                VStack(spacing: 0) {
                    ForEach(Array(entries.enumerated()), id: \.element.id) { i, row in
                        orderRow(row, at: i)
                    }
                }
            }
            .padding(.horizontal, -10)
            .overlay {
                if entries.isEmpty { Text("暂无运行中的应用").foregroundStyle(.secondary) }
            }
        }
        .padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 12)
        .frame(width: 366, height: 503)
    }
}
