import Foundation

actor HistoryStore {
    private let fileManager: FileManager
    private let historyURL: URL

    init(fileManager: FileManager = .default, historyURL: URL? = nil) {
        self.fileManager = fileManager
        self.historyURL = historyURL ?? fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Serein/history.json")
    }

    func load() -> [ExecutionOutcome] {
        guard let data = try? Data(contentsOf: historyURL),
              let history = try? JSONDecoder.serein.decode([ExecutionOutcome].self, from: data) else {
            return []
        }
        return history.sorted { $0.completedAt > $1.completedAt }
    }

    func append(_ outcome: ExecutionOutcome) throws -> [ExecutionOutcome] {
        var history = load()
        history.insert(outcome, at: 0)
        history = Array(history.prefix(100))
        try fileManager.createDirectory(
            at: historyURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder.serein.encode(history)
        try data.write(to: historyURL, options: [.atomic])
        return history
    }
}
