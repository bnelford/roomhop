import WebKit
import XCTest
@testable import RoomHop

/// Runs inside the app, so these read the real bundled `www` folder.
final class BundleSchemeHandlerTests: XCTestCase {
    private func get(_ path: String, range: String? = nil) -> FakeTask {
        var request = URLRequest(url: URL(string: "roomhop://app/" + path)!)
        request.setValue(range, forHTTPHeaderField: "Range")
        let task = FakeTask(request)
        BundleSchemeHandler().webView(WKWebView(), start: task)
        XCTAssertTrue(task.finished, path)
        return task
    }

    func testServesThePageAndItsModules() {
        let page = get("index.html")
        XCTAssertEqual(page.status, 200)
        XCTAssertEqual(page.header("Content-Type"), "text/html; charset=utf-8")
        XCTAssertFalse(page.body.isEmpty)

        let module = get("src/app.js")
        XCTAssertEqual(module.status, 200)
        XCTAssertEqual(module.header("Content-Type"), "text/javascript; charset=utf-8")
    }

    func testMissingFilesAndPathsOutsideThePageAre404() {
        for path in ["roomhop.config.json", "../Info.plist", "%2e%2e/Info.plist", ""] {
            XCTAssertEqual(get(path).status, 404, path)
        }
    }

    func testByteRanges() {
        let whole = get("index.html").body
        let count = whole.count

        let start = get("index.html", range: "bytes=0-1")
        XCTAssertEqual(start.status, 206)
        XCTAssertEqual(start.header("Content-Range"), "bytes 0-1/\(count)")
        XCTAssertEqual(start.header("Content-Length"), "2")
        XCTAssertEqual(start.body, whole.prefix(2))

        XCTAssertEqual(get("index.html", range: "bytes=10-").body, whole.dropFirst(10))
        XCTAssertEqual(get("index.html", range: "bytes=10-\(count * 2)").body, whole.dropFirst(10), "an end past the file is cut to fit")
    }

    func testUnsupportedRangesGetTheWholeFile() {
        for range in ["bytes=-5", "bytes=5-2", "bytes=0-1,4-5", "bytes=999999999-", "items=0-1"] {
            XCTAssertEqual(get("index.html", range: range).status, 200, range)
        }
    }
}

private final class FakeTask: NSObject, WKURLSchemeTask {
    let request: URLRequest
    private var response: HTTPURLResponse?
    private(set) var body = Data()
    private(set) var finished = false

    init(_ request: URLRequest) { self.request = request }

    var status: Int? { response?.statusCode }
    func header(_ name: String) -> String? { response?.value(forHTTPHeaderField: name) }

    func didReceive(_ response: URLResponse) { self.response = response as? HTTPURLResponse }
    func didReceive(_ data: Data) { body.append(data) }
    func didFinish() { finished = true }
    func didFailWithError(_ error: Error) {}
}
