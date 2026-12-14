import AppKit
import Combine

final class Brightness: ObservableObject {
    @Published private(set) var monitors: [Monitor] = []
    private let connected: () -> [Monitor]
    @Published var search = ""
    @Published var showingSettings = false
    @Published private(set) var sortMode: AppSort
    @Published var reversedDisplays: Bool {
        didSet { defaults.set(reversedDisplays, forKey: "reversedDisplays") }
    }
    var orderedMonitors: [Monitor] { reversedDisplays ? Array(monitors.reversed()) : monitors }
    private var order: AppOrder
    @Published private(set) var apps: [ApplicationRow] = []
    @Published private(set) var levels: [String: Int]
    @Published private(set) var privateApps: Set<String>
    @Published private(set) var privateDisplays: Set<String>
    var hasPrivacy: Bool { !privateDisplays.isEmpty || !privateApps.isEmpty }
    @Published var paused = false { didSet { apply() } }
    private let shading = Shading()
    private var owners: [pid_t: String] = [:]
    private let defaults: UserDefaults
    private let key = "relativeBrightness"
    var statusChanged: (() -> Void)?

    init(defaults: UserDefaults = .standard, connected: @escaping () -> [Monitor] = Monitor.connected) {
        self.defaults = defaults
        self.connected = connected
        sortMode = AppSort(rawValue: defaults.string(forKey: "appSort") ?? "") ?? .current
        reversedDisplays = defaults.bool(forKey: "reversedDisplays")
        order = AppOrder(defaults.stringArray(forKey: "manualAppOrder") ?? [])
        levels = (defaults.dictionary(forKey: key) as? [String: Int] ?? [:]).filter { (10..<100).contains($0.value) }
        privateApps = Set(defaults.stringArray(forKey: "privateApps") ?? [])
        privateDisplays = Set(defaults.stringArray(forKey: "privateDisplays") ?? [])
        shading.revealDisplay = { [weak self] id in
            guard let self, self.privateDisplays.remove(id) != nil else { return }
            self.savePrivacy()
        }
        refresh()
    }
    func refresh() {
        monitors = connected()
        let workspace = NSWorkspace.shared
        let front = workspace.frontmostApplication?.processIdentifier
        let windowOwners = Shading.visibleWindowOwners()
        let myPID = ProcessInfo.processInfo.processIdentifier
        var entries: [String: ApplicationRow] = [:]
        owners.removeAll()
        for app in workspace.runningApplications where app.processIdentifier != myPID && !app.isTerminated {
            let pid = app.processIdentifier
            guard let id = ApplicationRow.identifier(bundle: app.bundleIdentifier, executable: app.executableURL ?? app.bundleURL) else { continue }
            owners[pid] = id
            guard app.activationPolicy == .regular ||
                  (app.activationPolicy == .accessory && windowOwners.contains(pid)) else { continue }
            guard let name = app.localizedName ?? app.executableURL?.lastPathComponent else { continue }
            if entries[id]?.front == true { continue }
            entries[id] = ApplicationRow(id: id, title: name, icon: app.icon, front: pid == front)
        }
        apps = order.sorted(Array(entries.values), mode: sortMode, levels: levels)
        if sortMode == .manual { rememberOrder() }
        apply()
    }

    private func rememberOrder() {
        let old = order.saved
        order.record(apps.map(\.id))
        if old != order.saved { defaults.set(order.saved, forKey: "manualAppOrder") }
    }

    func selectSort(_ mode: AppSort) {
        if mode == .manual && order.saved.isEmpty { rememberOrder() }
        sortMode = mode
        defaults.set(mode.rawValue, forKey: "appSort")
        apps = order.sorted(apps, mode: mode, levels: levels)
        if mode == .manual { rememberOrder() }
    }

    @discardableResult
    func moveApp(_ id: String, to destination: Int) -> Bool {
        guard let from = apps.firstIndex(where: { $0.id == id }),
              apps.indices.contains(destination), from != destination else { return false }
        var moved = apps
        moved.insert(moved.remove(at: from), at: destination)
        apps = moved
        rememberOrder()
        sortMode = .manual
        defaults.set(sortMode.rawValue, forKey: "appSort")
        return true
    }

    func adjust(_ id: String, _ value: Int) {
        let level = min(100, max(10, value))
        if level == (levels[id] ?? 100) && !paused { return }
        if level == 100 { levels[id] = nil } else { levels[id] = level }
        save()
    }
    func reset() {
        levels.removeAll()
        save()
    }
    private func save() {
        defaults.set(levels, forKey: key)
        if paused { paused = false } else { apply() }
    }

    func togglePrivacy(for id: String) {
        privateApps.formSymmetricDifference([id])
        savePrivacy()
    }

    func toggleDisplayPrivacy(for id: String) {
        privateDisplays.formSymmetricDifference([id])
        savePrivacy()
    }

    func clearPrivacy() {
        guard hasPrivacy else { return }
        privateApps.removeAll()
        privateDisplays.removeAll()
        savePrivacy()
    }

    private func savePrivacy() {
        defaults.set(privateApps.sorted(), forKey: "privateApps")
        defaults.set(privateDisplays.sorted(), forKey: "privateDisplays")
        apply()
    }

    func effect(for id: String) -> WindowEffect? {
        if privateApps.contains(id) { return .privacy }
        guard !paused, let level = levels[id] else { return nil }
        return .dim(opacity: 1 - CGFloat(level) / 100)
    }

    func refreshPrivacyWindows(for pid: pid_t) {
        guard !privateApps.isEmpty else { return }
        // An accessory app may activate before we have learned its new PID.
        if owners[pid] == nil { refresh() } else { shading.refresh() }
    }

    private func apply() {
        shading.update(monitors, displayLevels: paused ? [:] : levels, privateDisplays: privateDisplays,
                       processes: owners.compactMapValues(effect(for:)))
        statusChanged?()
    }
    var overlayCount: Int { shading.panelCount }
    var clickThrough: Bool { shading.clickThrough }
}
