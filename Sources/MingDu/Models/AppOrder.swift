import Foundation

enum AppSort: String, CaseIterable {
    case current, name, manual

    var label: String {
        switch self {
        case .current: return "当前优先"
        case .name: return "按名称"
        case .manual: return "自定义"
        }
    }
}

struct AppOrder {
    private(set) var saved: [String]

    init(_ ids: [String]) {
        var seen = Set<String>()
        saved = ids.filter { seen.insert($0).inserted }
    }

    func sorted(_ entries: [ApplicationRow], mode: AppSort, levels: [String: Int]) -> [ApplicationRow] {
        let rank = Dictionary(uniqueKeysWithValues: saved.enumerated().map { ($1, $0) })
        return entries.sorted { a, b in
            switch mode {
            case .current:
                if a.front != b.front { return a.front }
                if (levels[a.id] != nil) != (levels[b.id] != nil) { return levels[a.id] != nil }
            case .manual:
                let first = rank[a.id] ?? Int.max, second = rank[b.id] ?? Int.max
                if first != second { return first < second }
            case .name: break
            }
            let order = a.title.localizedStandardCompare(b.title)
            return order == .orderedSame ? a.id < b.id : order == .orderedAscending
        }
    }

    // Keep the slots of closed applications when rearranging the ones on screen.
    mutating func record(_ visible: [String]) {
        let active = Set(visible)
        var pending = visible.makeIterator()
        saved = saved.map { active.contains($0) ? (pending.next() ?? $0) : $0 }
        saved.append(contentsOf: pending)
    }
}
