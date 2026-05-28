import UIKit
import WebKit
import UserNotifications
import FirebaseMessaging

/**
 * JS ↔ iOS bridge.
 * JS sends: window.webkit.messageHandlers.nativeBridge.postMessage(jsonString)
 * We reply via: webView.evaluateJavaScript("window._nativeBridgeCallback(id, success, payload)")
 */
class WebAppInterface: NSObject, WKScriptMessageHandler {

    private weak var viewController: ViewController?
    private var webView: WKWebView? { viewController?.view.subviews.compactMap { $0 as? WKWebView }.first }
    private let defaults = UserDefaults.standard

    init(viewController: ViewController) {
        self.viewController = viewController
    }

    func userContentController(_ userContentController: WKUserContentController,
                                didReceive message: WKScriptMessage) {
        guard let body = message.body as? String,
              let data = body.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }

        let action      = json["action"] as? String ?? ""
        let msgData     = json["data"]   as? [String: Any] ?? [:]
        let callbackId  = json["callbackId"] as? String ?? ""

        dispatch(action: action, data: msgData, callbackId: callbackId)
    }

    private func dispatch(action: String, data: [String: Any], callbackId: String) {
        switch action {
        case "push.requestPermission": handlePushPermission(callbackId)
        case "push.getToken":          handleGetPushToken(callbackId)
        case "push.subscribeTopic":    handleSubscribeTopic(data, callbackId)
        case "push.unsubscribeTopic":  handleUnsubscribeTopic(data, callbackId)
        case "navigation.openExternal":handleOpenExternal(data, callbackId)
        case "navigation.share":       handleShare(data, callbackId)
        case "navigation.getDeepLinkData": resolve(callbackId, success: true, payload: "{}")
        case "storage.set":            handleStorageSet(data, callbackId)
        case "storage.get":            handleStorageGet(data, callbackId)
        case "storage.remove":         handleStorageRemove(data, callbackId)
        case "device.getInfo":         handleDeviceInfo(callbackId)
        case "app.getVersion":         handleAppVersion(callbackId)
        case "update.check":           resolve(callbackId, success: true, payload: "{\"status\":\"ok\"}")
        case "ui.setStatusBarColor":   resolve(callbackId, success: true, payload: "{}")
        case "ui.vibrate":             handleVibrate(callbackId)
        case "ui.toast", "ui.setBadgeCount": resolve(callbackId, success: true, payload: "{}")
        default: resolve(callbackId, success: false, payload: "\"Unknown action: \(action)\"")
        }
    }

    // ===== Push =====
    private func handlePushPermission(_ cbId: String) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { [weak self] granted, _ in
            let token = self?.defaults.string(forKey: "fcm_token") ?? ""
            self?.resolve(cbId, success: true, payload: "{\"granted\":\(granted),\"token\":\"\(token)\"}")
        }
    }

    private func handleGetPushToken(_ cbId: String) {
        let token = defaults.string(forKey: "fcm_token") ?? ""
        resolve(cbId, success: true, payload: "{\"token\":\"\(token)\"}")
    }

    private func handleSubscribeTopic(_ data: [String: Any], _ cbId: String) {
        if let topic = data["topic"] as? String {
            Messaging.messaging().subscribe(toTopic: topic)
        }
        resolve(cbId, success: true, payload: "{}")
    }

    private func handleUnsubscribeTopic(_ data: [String: Any], _ cbId: String) {
        if let topic = data["topic"] as? String {
            Messaging.messaging().unsubscribe(fromTopic: topic)
        }
        resolve(cbId, success: true, payload: "{}")
    }

    // ===== Navigation =====
    private func handleOpenExternal(_ data: [String: Any], _ cbId: String) {
        if let urlStr = data["url"] as? String, let url = URL(string: urlStr) {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
        resolve(cbId, success: true, payload: "{}")
    }

    private func handleShare(_ data: [String: Any], _ cbId: String) {
        DispatchQueue.main.async { [weak self] in
            var items: [Any] = []
            if let text = data["text"] as? String { items.append(text) }
            if let urlStr = data["url"] as? String, let url = URL(string: urlStr) { items.append(url) }
            let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
            self?.viewController?.present(vc, animated: true)
        }
        resolve(cbId, success: true, payload: "{}")
    }

    // ===== Storage =====
    private func handleStorageSet(_ data: [String: Any], _ cbId: String) {
        if let key = data["key"] as? String, let value = data["value"] {
            defaults.set(value, forKey: "gkjewels_\(key)")
        }
        resolve(cbId, success: true, payload: "{}")
    }

    private func handleStorageGet(_ data: [String: Any], _ cbId: String) {
        let key = data["key"] as? String ?? ""
        let value = defaults.string(forKey: "gkjewels_\(key)") ?? ""
        let escaped = value.replacingOccurrences(of: "\"", with: "\\\"")
        resolve(cbId, success: true, payload: "{\"value\":\"\(escaped)\"}")
    }

    private func handleStorageRemove(_ data: [String: Any], _ cbId: String) {
        if let key = data["key"] as? String {
            defaults.removeObject(forKey: "gkjewels_\(key)")
        }
        resolve(cbId, success: true, payload: "{}")
    }

    // ===== Device =====
    private func handleDeviceInfo(_ cbId: String) {
        let device = UIDevice.current
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build   = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        let payload = """
        {"platform":"ios","os_version":"\(device.systemVersion)",
        "device_model":"\(device.model)",
        "app_version":"\(version)","app_build":"\(build)"}
        """
        resolve(cbId, success: true, payload: payload)
    }

    private func handleAppVersion(_ cbId: String) {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let build   = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        resolve(cbId, success: true, payload: "{\"app_version\":\"\(version)\",\"app_build\":\"\(build)\"}")
    }

    // ===== UI =====
    private func handleVibrate(_ cbId: String) {
        DispatchQueue.main.async {
            let feedback = UIImpactFeedbackGenerator(style: .light)
            feedback.impactOccurred()
        }
        resolve(cbId, success: true, payload: "{}")
    }

    // ===== Resolve =====
    private func resolve(_ callbackId: String, success: Bool, payload: String) {
        guard !callbackId.isEmpty else { return }
        let js = "window._nativeBridgeCallback('\(callbackId)',\(success),\(payload))"
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}
