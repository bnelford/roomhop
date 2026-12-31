import XCTest
@testable import RoomHop

final class PageStoreTests: XCTestCase {
    /// Doesn't exist yet, like Application Support on a new install.
    private let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func tearDown() {
        try? FileManager.default.removeItem(at: directory)
    }

    private func loaded() throws -> PageStore {
        var store = PageStore(directory: directory)
        try store.load()
        return store
    }

    func testStartsEmptyWithoutAFile() throws {
        XCTAssertEqual(try loaded().items, [:])
    }

    func testSavedValuesAreThereNextTime() throws {
        var store = try loaded()
        try store.set("[\"a\"]", for: "roomhop:stars")
        try store.set("Café 📍", for: "roomhop:here")
        XCTAssertEqual(try loaded().items, ["roomhop:stars": "[\"a\"]", "roomhop:here": "Café 📍"])
    }

    func testRemovedValuesStayRemoved() throws {
        var store = try loaded()
        try store.set("1", for: "roomhop:a")
        try store.set("2", for: "roomhop:b")
        try store.set(nil, for: "roomhop:a")
        XCTAssertEqual(try loaded().items, ["roomhop:b": "2"])
    }

    /// Treating a damaged file as empty would let the next save erase it.
    func testUnreadableFileThrows() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: directory.appendingPathComponent("roomhop.json"))
        XCTAssertThrowsError(try loaded())
    }
}
