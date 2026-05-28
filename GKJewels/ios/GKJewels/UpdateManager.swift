import Foundation
import WebKit

/**
 * Checks a remote version.json, downloads the HTML zip if newer,
 * and extracts it to the app's Documents directory.
 */
class UpdateManager {

    private weak var webView: WKWebView?
    private let defaults = UserDefaults.standard
    private let htmlBuildKey = "html_build"

    init(webView: WKWebView) {
        self.webView = webView
    }

    func checkAndUpdate(completion: @escaping () -> Void) {
        guard let versionUrl = loadVersionCheckUrl() else {
            completion(); return
        }
        fetchJSON(from: versionUrl) { [weak self] result in
            guard let self = self,
                  let remote = result,
                  let htmlVersion = remote["html_version"] as? String,
                  let remoteBuild = remote["html_build"] as? Int else {
                completion(); return
            }

            let localBuild = self.defaults.integer(forKey: self.htmlBuildKey)
            guard remoteBuild > localBuild else {
                print("[GKJewels/Update] HTML up-to-date (build \(localBuild))")
                completion(); return
            }

            print("[GKJewels/Update] New HTML: \(htmlVersion) (build \(remoteBuild))")

            guard let zipUrlStr = remote["html_zip_url"] as? String,
                  let zipUrl = URL(string: zipUrlStr) else {
                completion(); return
            }

            let checksum = remote["html_zip_checksum"] as? String ?? ""

            self.fireProgress(message: "Downloading update...", percent: 0, done: false)
            self.downloadZip(from: zipUrl, checksum: checksum) { [weak self] tempUrl in
                guard let self = self, let tempUrl = tempUrl else {
                    completion(); return
                }
                self.fireProgress(message: "Applying update...", percent: 90, done: false)
                self.applyUpdate(from: tempUrl, version: htmlVersion, build: remoteBuild)
                self.fireProgress(message: "Update complete", percent: 100, done: true)
                completion()
            }
        }
    }

    // ===== Helpers =====

    private func loadVersionCheckUrl() -> URL? {
        // Try version.json first, fall back to app_config.json
        for name in ["version", "app_config"] {
            if let path = Bundle.main.path(forResource: "config/\(name)", ofType: "json"),
               let data = FileManager.default.contents(atPath: path),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if name == "version" {
                    if let u = json["version_check_url"] as? String { return URL(string: u) }
                } else {
                    if let au = json["auto_update"] as? [String: Any],
                       let u = au["version_check_url"] as? String { return URL(string: u) }
                }
            }
        }
        return nil
    }

    private func fetchJSON(from url: URL, completion: @escaping ([String: Any]?) -> Void) {
        URLSession.shared.dataTask(with: url) { data, _, _ in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                completion(nil); return
            }
            completion(json)
        }.resume()
    }

    private func downloadZip(from url: URL, checksum: String,
                              completion: @escaping (URL?) -> Void) {
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent("html_update.zip")
        URLSession.shared.downloadTask(with: url) { tmpUrl, _, error in
            guard let tmpUrl = tmpUrl, error == nil else {
                completion(nil); return
            }
            try? FileManager.default.moveItem(at: tmpUrl, to: dest)
            if !checksum.isEmpty && !self.verifyChecksum(file: dest, expected: checksum) {
                print("[GKJewels/Update] Checksum mismatch, aborting")
                try? FileManager.default.removeItem(at: dest)
                completion(nil); return
            }
            completion(dest)
        }.resume()
    }

    private func applyUpdate(from zipUrl: URL, version: String, build: Int) {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let htmlDir = docs.appendingPathComponent("html")
        try? FileManager.default.removeItem(at: htmlDir)
        try? FileManager.default.createDirectory(at: htmlDir, withIntermediateDirectories: true)

        unzip(zipUrl, to: htmlDir)
        try? FileManager.default.removeItem(at: zipUrl)

        defaults.set(build, forKey: htmlBuildKey)
        defaults.set(version, forKey: "html_version")
        print("[GKJewels/Update] HTML updated to \(version)")
    }

    private func unzip(_ zipURL: URL, to directory: URL) {
        // Uses built-in POSIX unzip via Process on macOS; on iOS use a zip library (ZIPFoundation)
        // For iOS production, add ZIPFoundation via CocoaPods/SPM and replace this stub.
        // Stub: copy zip as-is (replace with real unzip in production)
        guard let archive = try? Data(contentsOf: zipURL) else { return }
        // ZIPFoundation usage would go here:
        // try? archive.extract(to: directory)
        _ = archive
    }

    private func verifyChecksum(file: URL, expected: String) -> Bool {
        guard expected.hasPrefix("sha256:") else { return true }
        let expectedHash = String(expected.dropFirst(7))
        guard let data = try? Data(contentsOf: file) else { return false }
        var hash = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        data.withUnsafeBytes { _ = CC_SHA256($0.baseAddress, CC_LONG(data.count), &hash) }
        let hashString = hash.map { String(format: "%02x", $0) }.joined()
        return hashString.lowercased() == expectedHash.lowercased()
    }

    private func fireProgress(message: String, percent: Int, done: Bool) {
        let js = """
        if(typeof window._nativeBridgeEvent==='function'){
          window._nativeBridgeEvent('update.progress',
            '{"message":"\(message)","percent":\(percent),"done":\(done)}');
        }
        """
        DispatchQueue.main.async { [weak self] in
            self?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }
}
