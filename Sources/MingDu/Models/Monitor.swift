import AppKit

struct Monitor: Identifiable {
    let id: String
    let name: String
    let model: String
    let frame: CGRect
    let primary: Bool

    static func connected() -> [Monitor] {
        let screens = NSScreen.screens.sorted {
            $0.frame.minX == $1.frame.minX ? $0.frame.maxY > $1.frame.maxY : $0.frame.minX < $1.frame.minX
        }
        return screens.enumerated().compactMap { index, screen in
            guard let id = (screen.deviceDescription[.init("NSScreenNumber")] as? NSNumber)?.uint32Value else { return nil }
            let key = CGDisplayCreateUUIDFromDisplayID(id).map { CFUUIDCreateString(nil, $0.takeRetainedValue()) as String } ?? String(id)
            var label = "显示器 \(index + 1)"
            if screens.count == 1 { label = "显示器" }
            if screens.count == 2 {
                let a = screens[0].frame, b = screens[1].frame
                if abs(a.midX - b.midX) >= abs(a.midY - b.midY) {
                    label = index == 0 ? "左屏" : "右屏"
                } else { label = screen.frame.midY > (a.midY + b.midY) / 2 ? "上屏" : "下屏" }
            }
            return Monitor(id: key, name: label, model: screen.localizedName, frame: screen.frame, primary: id == CGMainDisplayID())
        }
    }
}
