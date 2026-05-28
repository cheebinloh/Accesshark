import UIKit
import WebKit

class ViewController: UIViewController {

    private var webView: WKWebView!
    private var updateManager: UpdateManager!
    private var pendingDeepLinkURL: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1)
        setupWebView()
        setupNotificationObservers()
        updateManager = UpdateManager(webView: webView)
        updateManager.checkAndUpdate { [weak self] in
            self?.loadApp()
        }
    }

    // ===== WebView Setup =====
    private func setupWebView() {
        let config = WKWebViewConfiguration()

        // JS bridge
        let bridge = WebAppInterface(viewController: self)
        config.userContentController.add(bridge, name: "nativeBridge")

        // Allow file access for local HTML
        config.preferences.javaScriptEnabled = true
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.navigationDelegate = self
        webView.uiDelegate = self

        // Dark background to avoid white flash
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 0.06, green: 0.06, blue: 0.06, alpha: 1)

        view.addSubview(webView)
    }

    // ===== Load App =====
    private func loadApp() {
        let fileManager = FileManager.default
        let docsDir = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first!
        let updatedIndex = docsDir.appendingPathComponent("html/index.html")

        if fileManager.fileExists(atPath: updatedIndex.path) {
            let allowingURL = docsDir.appendingPathComponent("html")
            webView.loadFileURL(updatedIndex, allowingReadAccessTo: allowingURL)
        } else if let bundleIndex = Bundle.main.url(forResource: "html/index", withExtension: "html") {
            let allowingURL = bundleIndex.deletingLastPathComponent()
            webView.loadFileURL(bundleIndex, allowingReadAccessTo: allowingURL)
        }
    }

    // ===== Deep Link Handling =====
    private func setupNotificationObservers() {
        NotificationCenter.default.addObserver(
            self, selector: #selector(handleDeepLinkNotification(_:)),
            name: .deepLinkReceived, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(handlePushNotification(_:)),
            name: .pushNotificationReceived, object: nil)
    }

    @objc private func handleDeepLinkNotification(_ notification: Notification) {
        guard let url = notification.userInfo?["url"] as? URL else { return }
        if webView.url == nil {
            pendingDeepLinkURL = url
        } else {
            deliverDeepLink(url)
        }
    }

    private func deliverDeepLink(_ url: URL) {
        let route = parseRoute(from: url)
        let params = parseParams(from: url)
        let paramsJson = params.map { "\"\($0.key)\":\"\($0.value)\"" }.joined(separator: ",")
        let js = """
        if(typeof window._nativeBridgeEvent==='function'){
          window._nativeBridgeEvent('deeplink','{"route":"\(route)","params":{\(paramsJson)}}');
        }
        """
        DispatchQueue.main.async { [weak self] in
            self?.webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func parseRoute(from url: URL) -> String {
        let components = url.pathComponents.filter { $0 != "/" }
        return components.first ?? "home"
    }

    private func parseParams(from url: URL) -> [String: String] {
        var params: [String: String] = [:]
        let components = url.pathComponents.filter { $0 != "/" }
        if components.count > 1 { params["id"] = components[1] }
        if let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems {
            for item in queryItems {
                if let val = item.value { params[item.name] = val }
            }
        }
        return params
    }

    @objc private func handlePushNotification(_ notification: Notification) {
        guard let userInfo = notification.userInfo else { return }
        let title = userInfo["title"] as? String ?? ""
        let body  = userInfo["body"]  as? String ?? userInfo["aps"] != nil ? "New notification" : ""
        let escaped = body.replacingOccurrences(of: "\"", with: "\\\"")
        let js = """
        if(typeof window._nativeBridgeEvent==='function'){
          window._nativeBridgeEvent('push.received','{"title":"\(title)","body":"\(escaped)"}');
        }
        """
        DispatchQueue.main.async { [weak self] in
            self?.webView.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }
}

// MARK: - WKNavigationDelegate
extension ViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let url = pendingDeepLinkURL {
            pendingDeepLinkURL = nil
            deliverDeepLink(url)
        }
    }
}

// MARK: - WKUIDelegate
extension ViewController: WKUIDelegate {}
