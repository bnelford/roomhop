import UIKit
import WebKit

/// Shows the bundled web app and supplies the native features it needs.
final class ScheduleViewController: UIViewController {
    private var store: PageStore
    private(set) var webView: WKWebView!
    private let reminders = Reminders()
    /// Looks the same as the launch screen, and covers the page until it has drawn.
    private let splash = UIImageView(image: UIImage(named: "LaunchLogo"))
    private var loaded = false
    private var saveFailureShown = false

    init(store: PageStore = PageStore()) {
        self.store = store
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("Not used") }

    override func viewDidLoad() {
        super.viewDidLoad()
        let background = UIColor(named: "LaunchBackground") // --bg in index.html
        view.backgroundColor = background

        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: BundleSchemeHandler.scheme)
        configuration.userContentController.add(WeakMessageHandler(self), name: "app")
        configuration.userContentController.addScriptMessageHandler(reminders, contentWorld: .page, name: "allowReminders")
        // Everything worth keeping is in PageStore.
        configuration.websiteDataStore = .nonPersistent()
        // iPad defaults to desktop mode, which ignores the real width in Split View.
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        // The tour plays one voiceover clip after another from a single tap.
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.allowsInlineMediaPlayback = true

        webView = WKWebView(frame: view.bounds, configuration: configuration)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = background
        // The page fills the screen and pads itself with env(safe-area-inset-*).
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        #if DEBUG
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        #endif
        view.addSubview(webView)

        splash.frame = view.bounds
        splash.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        splash.contentMode = .center
        splash.backgroundColor = background
        view.addSubview(splash)
    }

    private func liftSplash() {
        UIView.animate(withDuration: 0.25) { self.splash.alpha = 0 } completion: { _ in self.splash.removeFromSuperview() }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !loaded { start() }
    }

    private func start() {
        do {
            try store.load()
            loaded = true
            open(BundleSchemeHandler.page)
            // The page says when it's ready. If it never does, show whatever is there.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.liftSplash() }
        } catch {
            // Don't open a blank page: its first save would replace the file.
            let alert = UIAlertController(title: "Can’t open your saved schedule", message: error.localizedDescription, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Try Again", style: .default) { [weak self] _ in self?.start() })
            present(alert, animated: true)
        }
    }

    /// Hands the page the current saved data each time, so a reload never brings back old data.
    private func open(_ url: URL) {
        let saved = String(decoding: try! JSONEncoder().encode(store.items), as: UTF8.self)
        let bridge = try! String(contentsOf: Bundle.main.url(forResource: "Bridge", withExtension: "js")!, encoding: .utf8)
        let controller = webView.configuration.userContentController
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(
            source: "(function () { 'use strict';\nconst SAVED = \(saved);\n\(bridge)\n})();",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        webView.load(URLRequest(url: url))
    }

    // MARK: Requests from the page

    private func save(_ value: String?, for key: String) {
        do {
            try store.set(value, for: key)
            saveFailureShown = false
        } catch {
            guard !saveFailureShown else { return }
            saveFailureShown = true
            showMessage("Your changes aren’t being saved", error.localizedDescription)
        }
    }

    private func scan() {
        guard presentedViewController == nil else { return }
        let scanner = ScannerViewController { [weak self] link in self?.open(link.pageURL) }
        let navigation = UINavigationController(rootViewController: scanner)
        navigation.overrideUserInterfaceStyle = .dark
        present(navigation, animated: true)
    }

    private func share(_ url: URL, title: String) {
        guard presentedViewController == nil else { return }
        let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        sheet.title = title
        // iPad shows this as a popover, which needs an anchor.
        sheet.popoverPresentationController?.sourceView = view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
        sheet.popoverPresentationController?.permittedArrowDirections = []
        present(sheet, animated: true)
    }

    private func printSigns(_ images: [Data]) {
        guard presentedViewController == nil else { return }
        let info = UIPrintInfo.printInfo()
        info.jobName = "RoomHop room signs"
        info.outputType = .general
        let printer = UIPrintInteractionController()
        printer.printInfo = info
        printer.printingItems = images
        if traitCollection.userInterfaceIdiom == .pad {
            let anchor = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            printer.present(from: anchor, in: view, animated: true)
        } else {
            printer.present(animated: true)
        }
    }

    private func showMessage(_ title: String, _ message: String) {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}

// MARK: - Messages from Bridge.js

extension ScheduleViewController: WKScriptMessageHandler {
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any], let type = body["type"] as? String else { return }
        let string = { (name: String) in body[name] as? String }
        switch type {
        case "set":
            if let key = string("key"), let value = string("value") { save(value, for: key) }
        case "remove":
            if let key = string("key") { save(nil, for: key) }
        case "copy":
            UIPasteboard.general.string = string("text")
        case "share":
            if let url = string("url").flatMap(URL.init(string:)) { share(url, title: string("title") ?? "") }
        case "print":
            printSigns((body["images"] as? [String] ?? []).compactMap { Data(base64Encoded: $0) })
        case "reminders":
            reminders.replaceAll(with: body["list"] as? [[String: Any]] ?? [])
        case "ready":
            liftSplash()
        case "scan":
            scan()
        default:
            break
        }
    }
}

/// WKUserContentController retains its handlers; this avoids a retain cycle.
private final class WeakMessageHandler: NSObject, WKScriptMessageHandler {
    private weak var target: WKScriptMessageHandler?
    init(_ target: WKScriptMessageHandler) { self.target = target }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.userContentController(controller, didReceive: message)
    }
}

// MARK: - Navigation

extension ScheduleViewController: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url, url.scheme != BundleSchemeHandler.scheme else { return decisionHandler(.allow) }
        // Everything that isn't the bundled page opens outside the app.
        if action.navigationType == .linkActivated { UIApplication.shared.open(url) }
        decisionHandler(.cancel)
    }

    /// iOS can stop the page's process to free memory, which leaves a blank view.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        open(BundleSchemeHandler.page)
    }
}
