import AppKit
import Foundation

struct FullDiskAccessManager {
    var protectedLocationAccessDetected: Bool {
        let probes = [
            "~/Library/Safari/History.db",
            "~/Library/Messages/chat.db",
            "~/Library/Mail"
        ]
        let resolver = PathResolver()
        return probes.contains { probe in
            let url = resolver.resolve(probe)
            if FileManager.default.fileExists(atPath: url.path) {
                return FileManager.default.isReadableFile(atPath: url.path)
            }
            return false
        }
    }

    func openSystemSettings() {
        let deepLink = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
        if let deepLink { NSWorkspace.shared.open(deepLink) }
    }
}
