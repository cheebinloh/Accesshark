# GK Jewels — Project Progress

_Last updated: 2026-05-25_

---

## Overall Status

| Platform | Build | Push Notif | Deep Links | OTA Update | API |
|----------|-------|-----------|------------|------------|-----|
| Android  | ✅ Compiles | ⚠️ Wired, untested | ⚠️ Wired, untested | ⚠️ Wired, untested | ⚠️ Placeholder URLs |
| iOS      | ⚠️ Code done, Xcode project not set up | ⚠️ Wired, untested | ⚠️ Wired, untested | ⚠️ Stub (needs ZIPFoundation) | ⚠️ Placeholder URLs |
| Web (HTML) | ✅ Renders | N/A | N/A | N/A | ⚠️ Placeholder URLs |

---

## ✅ Completed

### Project Structure
- [x] `config/` folder — `app_config.json`, `version.json`
- [x] `html/` folder — `index.html`, `css/style.css`, `js/bridge.js`, `js/app.js`
- [x] Sync scripts — `sync_all.ps1`, `sync_android.ps1/.sh`, `sync_ios.ps1/.sh`
- [x] Server tools — `server/version.json`, `server/make_release.ps1`
- [x] `README.md` with full setup guide

### Android
- [x] `MainActivity.java` — WebView shell, deep link handling, lifecycle
- [x] `WebAppInterface.java` — full JS ↔ Android bridge (push, storage, device, share, navigation)
- [x] `UpdateManager.java` — OTA HTML update (version check → download → checksum → unzip → reload)
- [x] `FCMService.java` — FCM token handling, foreground/background notifications, deep link tap
- [x] `AndroidManifest.xml` — custom scheme (`gkjewels://`), App Links (`app.gkjewels.com`), FCM service, notification metadata
- [x] `build.gradle` — Firebase BOM, AndroidX, AGP 8.9.1
- [x] `gradle.properties` — `android.useAndroidX=true`, `android.enableJetifier=true`
- [x] `google-services.json` — real Firebase project (`gkjewels-998d1`) connected
- [x] Launcher icons — vector XML (crescent arc + beads + diamond matching GK Jewels brand mark)
- [x] Notification icon — monochrome `ic_notification.xml`
- [x] `proguard-rules.pro` — WebView bridge, Firebase keeps
- [x] `strings.xml`, `styles.xml`, `network_security_config.xml`

### Build Errors Fixed
- [x] `android.useAndroidX` not enabled → added `gradle.properties`
- [x] `google-services.json` missing → added real Firebase config
- [x] Package name mismatch `com.gkjewels.app.debug` → removed `applicationIdSuffix`
- [x] `mipmap/ic_launcher not found` → created all mipmap XML resources

### iOS (Code Complete — Xcode setup pending)
- [x] `AppDelegate.swift` — Firebase init, APNs registration, FCM delegate, push tap handler
- [x] `SceneDelegate.swift` — universal link / custom URL scheme handling
- [x] `ViewController.swift` — WKWebView setup, deep link delivery, push forwarding
- [x] `WebAppInterface.swift` — full JS ↔ iOS bridge (mirrors Android bridge)
- [x] `UpdateManager.swift` — OTA HTML update (stub unzip — needs ZIPFoundation)
- [x] `Info.plist` — custom URL scheme, scene manifest, ATS config
- [x] `Podfile` — Firebase, ZIPFoundation

---

## ⚠️ Needs Action

### Android — Before First Test Run

- [ ] **Replace launcher icon with real logo PNG**
  - In Android Studio: right-click `res/` → New → Image Asset
  - Source: GK Jewels logo PNG (transparent background)
  - Background color: `#0f0f0f`

- [ ] **Fill in real API URLs** in `config/app_config.json`
  - `api.base_url` → your actual API server
  - `auto_update.version_check_url` → where you'll host `server/version.json`
  - Run `.\sync_all.ps1` after editing

- [ ] **Test push notifications end-to-end**
  - Send a test message from Firebase Console → Cloud Messaging
  - Verify foreground toast appears in WebView
  - Verify background system notification appears and taps correctly

- [ ] **Test deep links**
  - Custom scheme: `adb shell am start -W -a android.intent.action.VIEW -d "gkjewels://product/1" com.gkjewels.app`
  - App Links: requires `assetlinks.json` hosted at `https://app.gkjewels.com/.well-known/assetlinks.json`

- [ ] **Set up App Links verification** (`assetlinks.json` on your domain):
  ```json
  [{
    "relation": ["delegate_permission/common.handle_all_urls"],
    "target": {
      "namespace": "android_app",
      "package_name": "com.gkjewels.app",
      "sha256_cert_fingerprints": ["YOUR_SIGNING_KEY_SHA256"]
    }
  }]
  ```

### iOS — Before Any Build

- [ ] **Create Xcode project**
  - Open Xcode → File → New → Project → App
  - Product name: `GKJewels`, Bundle ID: `com.gkjewels.app`
  - Copy all Swift files from `ios/GKJewels/` into the project
  - Copy `ios/GKJewels/Resources/` into the bundle (add to Copy Bundle Resources)
  - Add `Info.plist` entries

- [ ] **Run `pod install`**
  ```bash
  cd ios && pod install
  # Open GKJewels.xcworkspace (not .xcodeproj)
  ```

- [ ] **Add `GoogleService-Info.plist`**
  - Download from Firebase Console → Project Settings → iOS app
  - Bundle ID must be `com.gkjewels.app`
  - Drag into Xcode project (Copy items if needed ✓)

- [ ] **Enable capabilities in Xcode** (Signing & Capabilities tab):
  - ☐ Push Notifications
  - ☐ Background Modes → Remote notifications
  - ☐ Associated Domains → `applinks:app.gkjewels.com`

- [ ] **Fix `UpdateManager.swift` unzip stub**
  - ZIPFoundation is in Podfile — replace the stub in `UpdateManager.swift`:
    ```swift
    import ZIPFoundation
    // In applyUpdate():
    let archive = try Archive(url: zipURL, accessMode: .read)
    try archive.extract(to: htmlDir)
    ```
  - Add `import CommonCrypto` to the file (for SHA-256 checksum)

- [ ] **Set up Universal Links** (`apple-app-site-association` on your domain):
  ```json
  {
    "applinks": {
      "apps": [],
      "details": [{"appID": "TEAMID.com.gkjewels.app", "paths": ["/*"]}]
    }
  }
  ```

### Web / API

- [ ] **Replace mock product data** in `html/js/app.js`
  - `_mockProducts()` is used as fallback — wire up real API responses
  - Add auth token handling in `apiGet()` / `apiPost()` once login is ready

- [ ] **Wire up cart persistence**
  - `addToCart()` and `_getCart()` use `NativeBridge.storageSet/Get` — works in native app
  - For browser testing, add a `localStorage` fallback in `bridge.js`

### OTA Update Flow

- [ ] **Set up version server**
  - Host `server/version.json` at the URL in `app_config.json`
  - Host the HTML zip at the URL in `version.json`
  - Test: change `html_build` to `2` on server, reinstall app, verify HTML updates on launch

- [ ] **Generate first release package**
  ```powershell
  .\server\make_release.ps1 -Version "1.0.0" -Build 1
  ```
  Upload the zip + updated `version.json` to your server.

---

## 🔜 Next Steps (Recommended Order)

1. **Run the Android debug build** — confirm it installs on device/emulator
2. **Replace icon** via Android Studio Image Asset Studio (use your logo PNG)
3. **Update `config/app_config.json`** with real API and version server URLs → `.\sync_all.ps1`
4. **Set up Xcode project** for iOS and run `pod install`
5. **Add `GoogleService-Info.plist`** to iOS
6. **Enable iOS capabilities** (Push + Associated Domains)
7. **Fix iOS UpdateManager unzip** with ZIPFoundation
8. **Test push notifications** on both platforms
9. **Test deep links** on both platforms
10. **Deploy version server** and test OTA update
11. **Wire real API** into `html/js/app.js`
12. **App store setup** — signing certificates, provisioning profiles, Play Console / App Store Connect

---

## File Quick-Reference

| File | Purpose |
|------|---------|
| `config/app_config.json` | **Edit this** for API URLs, FCM, deep link scheme |
| `config/version.json` | Local HTML version metadata |
| `html/js/app.js` | All page logic and API calls |
| `html/js/bridge.js` | JS ↔ Native unified API |
| `android/app/src/main/java/.../WebAppInterface.java` | Android bridge implementation |
| `ios/GKJewels/WebAppInterface.swift` | iOS bridge implementation |
| `server/version.json` | **Host this** on your version server |
| `server/make_release.ps1` | Run to package and checksum a new HTML release |
| `sync_all.ps1` | Run after editing `html/` or `config/` |
