import Foundation

struct PathResolver {
    let homeURL: URL
    let temporaryURL: URL

    init(
        homeURL: URL = FileManager.default.homeDirectoryForCurrentUser,
        temporaryURL: URL = FileManager.default.temporaryDirectory
    ) {
        self.homeURL = homeURL.standardizedFileURL
        self.temporaryURL = temporaryURL.standardizedFileURL
    }

    func resolve(_ location: String) -> URL {
        if location == "~" { return homeURL }
        if location.hasPrefix("~/") {
            return homeURL.appendingPathComponent(String(location.dropFirst(2))).standardizedFileURL
        }
        if location == "$TMPDIR" { return temporaryURL }
        if location.hasPrefix("$TMPDIR/") {
            return temporaryURL.appendingPathComponent(String(location.dropFirst(8))).standardizedFileURL
        }
        return URL(fileURLWithPath: location).standardizedFileURL
    }
}
