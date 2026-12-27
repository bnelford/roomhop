import UniformTypeIdentifiers
import WebKit

/// Serves the bundled `www` folder at roomhop://app/. The page is made of ES
/// modules, which WebKit won't load from file:// URLs.
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "roomhop"
    static let page = URL(string: "roomhop://app/index.html")!

    private let root = Bundle.main.resourceURL!.appendingPathComponent("www").standardizedFileURL

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        let url = task.request.url!
        let file = root.appendingPathComponent(url.path).standardizedFileURL
        // A missing file is normal for one request: roomhop.config.json is optional.
        guard file.path.hasPrefix(root.path + "/"), let data = try? Data(contentsOf: file) else {
            return respond(to: task, status: 404, headers: [:], body: Data())
        }
        var headers = [
            "Content-Type": Self.contentType(file.pathExtension),
            "Accept-Ranges": "bytes",
            "Cache-Control": "no-store",
        ]
        // The media player reads the tour's voiceover in byte ranges.
        if let range = Self.byteRange(task.request.value(forHTTPHeaderField: "Range"), count: data.count) {
            headers["Content-Range"] = "bytes \(range.lowerBound)-\(range.upperBound - 1)/\(data.count)"
            respond(to: task, status: 206, headers: headers, body: data.subdata(in: range))
        } else {
            respond(to: task, status: 200, headers: headers, body: data)
        }
    }

    /// Every response is sent in full from `start`, so there is nothing to cancel.
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func respond(to task: WKURLSchemeTask, status: Int, headers: [String: String], body: Data) {
        var headers = headers
        headers["Content-Length"] = String(body.count)
        task.didReceive(HTTPURLResponse(url: task.request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!)
        task.didReceive(body)
        task.didFinish()
    }

    private static func contentType(_ ext: String) -> String {
        // WebKit refuses to run a module without a JavaScript type.
        if ext == "js" { return "text/javascript; charset=utf-8" }
        let type = UTType(filenameExtension: ext)
        let mime = type?.preferredMIMEType ?? "application/octet-stream"
        return type?.conforms(to: .text) == true ? mime + "; charset=utf-8" : mime
    }

    /// Parses "bytes=a-b" and "bytes=a-". Anything else gets the whole file.
    private static func byteRange(_ header: String?, count: Int) -> Range<Int>? {
        guard let header, header.hasPrefix("bytes=") else { return nil }
        let parts = header.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, let start = Int(parts[0]), start < count else { return nil }
        let end = min(Int(parts[1]) ?? count - 1, count - 1)
        return start <= end ? start..<(end + 1) : nil
    }
}
