import Foundation

/// Keeps what the page would put in localStorage in a real file in Application
/// Support. Unlike web view storage, this can't be evicted by WebKit, has no
/// 5 MB limit, and is included in the device's normal iPhone/iPad backups.
struct PageStore {
    let fileURL: URL
    private(set) var items: [String: String] = [:]

    init(directory: URL = .applicationSupportDirectory) {
        fileURL = directory.appendingPathComponent("roomhop.json")
    }

    /// A missing file means nothing has been saved yet. An existing file that
    /// can't be read throws, so the caller never overwrites it with a blank one.
    mutating func load() throws {
        do {
            items = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: fileURL))
        } catch CocoaError.fileReadNoSuchFile {
            items = [:]
        }
    }

    mutating func set(_ value: String?, for key: String) throws {
        guard items[key] != value else { return }
        items[key] = value
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(items).write(to: fileURL, options: .atomic)
    }
}
