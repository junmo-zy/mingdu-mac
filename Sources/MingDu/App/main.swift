import AppKit

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
if CommandLine.arguments.contains("--check") {
    try checks()
    exit(0)
}
let delegate = MenuController()
application.delegate = delegate
application.run()
