import AppKit
import CryptoKit

struct ApplicationRow: Identifiable {
    let id: String
    let title: String
    let icon: NSImage?
    let front: Bool

    static func identifier(bundle: String?, executable: URL?) -> String? {
        if let bundle, !bundle.isEmpty { return bundle }
        guard let executable else { return nil }
        // IDs also travel with drag-and-drop. Keep the local file path private.
        let digest = SHA256.hash(data: Data(executable.standardizedFileURL.path.utf8))
        return "exec:" + Data(digest).base64EncodedString()
    }

    func matches(_ text: String) -> Bool {
        text.isEmpty || title.localizedCaseInsensitiveContains(text) ||
            (!id.hasPrefix("exec:") && id.localizedCaseInsensitiveContains(text))
    }
}
