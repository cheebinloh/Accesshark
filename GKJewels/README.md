# GK Jewels — Hybrid Mobile App

WebView-based hybrid app for Android and iOS. HTML/CSS/JS lives in `html/`, app config in `config/`. Edit either folder and run the sync script — no native rebuild needed.

---

## Project Structure

```
GKJewels/
├── config/                     ← App configuration (synced to both platforms)
│   ├── app_config.json         ← API URLs, deep link scheme, push settings
│   └── version.json            ← Current local HTML version metadata
│
├── html/                       ← Web app (synced to both platforms)
│   ├── index.html
│   ├── css/style.css
│   └── js/
│       ├── bridge.js           ← JS ↔ Native bridge (works on Android & iOS)
│       └── app.js              ← Routing, API calls, page rendering
│
├── android/                    ← Android native project
│   └── app/src/main/
│       ├── assets/             ← config/ and html/ are synced here
│       └── java/com/gkjewels/app/
│           ├── MainActivity.java
│           ├── WebAppInterface.java   ← AndroidBridge implementation
│           ├── UpdateManager.java     ← Auto HTML update logic
│           └── FCMService.java        ← Push notifications
│
├── ios/                        ← iOS native project
│   ├── GKJewels/
│   │   ├── AppDelegate.swift
│   │   ├── SceneDelegate.swift
│   │   ├── ViewController.swift
│   │   ├── WebAppInterface.swift     ← WKScriptMessageHandler bridge
│   │   ├── UpdateManager.swift       ← Auto HTML update logic
│   │   └── Info.plist
│   └── Podfile
│
├── server/
│   ├── version.json            ← Host this on your version server
│   └── make_release.ps1        ← Packages html/ into a zip for OTA update
│
├── sync_android.ps1            ← Sync config+html to Android (Windows)
├── sync_android.sh             ← Sync config+html to Android (Mac/Linux)
├── sync_ios.ps1                ← Sync config+html to iOS (Windows)
├── sync_ios.sh                 ← Sync config+html to iOS (Mac/Linux)
└── sync_all.ps1                ← Sync both at once (Windows)
```

---

## Quick Start

### 1. Configure

Edit `config/app_config.json`:
- Set `api.base_url` to your API server
- Set `auto_update.version_check_url` to where you host `server/version.json`
- Set `deeplink.scheme` (default: `gkjewels`)
- Add your Firebase `push_notification.firebase_sender_id`

### 2. Sync to native projects

**Windows:**
```powershell
.\sync_all.ps1
```
**Mac/Linux:**
```bash
./sync_android.sh && ./sync_ios.sh
```

### 3. Android setup

1. Place your `google-services.json` in `android/app/`
2. Open `android/` in Android Studio
3. Build and run

### 4. iOS setup

1. Place your `GoogleService-Info.plist` in `ios/GKJewels/`
2. Run `cd ios && pod install`
3. Open `GKJewels.xcworkspace` in Xcode
4. Enable capabilities: **Push Notifications**, **Background Modes** (Remote notifications), **Associated Domains**
5. Add Associated Domain: `applinks:app.gkjewels.com`
6. Build and run

---

## Features

### Auto HTML Update (OTA)

On launch, the app checks `version_check_url`. If `html_build` on the server is higher than the locally stored build:
1. Downloads the zip from `html_zip_url`
2. Verifies SHA-256 checksum
3. Extracts to internal storage
4. WebView loads from internal storage on next launch

**To release an update:**
```powershell
.\server\make_release.ps1 -Version "1.0.1" -Build 2
```
Then upload the generated zip and `server/version.json` to your version server.

### Push Notifications

- **Android**: Firebase Cloud Messaging. Token stored in `SharedPreferences["fcm_token"]`.
- **iOS**: APNs via Firebase. Token stored in `UserDefaults["fcm_token"]`.

Send a notification payload with a `deeplink` key to open a specific route:
```json
{
  "notification": { "title": "New Arrival", "body": "Check our latest gold rings!" },
  "data": { "deeplink": "gkjewels://product/42" }
}
```

### Deep Links

| Platform | Format | Example |
|----------|--------|---------|
| Custom scheme | `gkjewels://<route>/<id>` | `gkjewels://product/42` |
| Android App Link | `https://app.gkjewels.com/<route>/<id>` | `https://app.gkjewels.com/product/42` |
| iOS Universal Link | `https://app.gkjewels.com/<route>/<id>` | same |

Routes: `home`, `product`, `category`, `order`, `catalogue`, `cart`, `profile`

### JS ↔ Native Bridge

In your HTML/JS, use `NativeBridge`:
```js
// Push token
const { token } = await NativeBridge.getPushToken();

// Secure storage
await NativeBridge.storageSet('user_id', '123');
const { value } = await NativeBridge.storageGet('user_id');

// Share
await NativeBridge.share('GK Jewels', 'Check this ring!', 'https://...');

// Device info
const info = await NativeBridge.getDeviceInfo();
// { platform: 'android', os_version: '14', app_version: '1.0.0', ... }
```

---

## Editing the Web App

Edit files in `html/` and `config/`. Run `.\sync_all.ps1` (Windows) or the `.sh` equivalents on Mac/Linux after each change before building native.

For over-the-air updates without a new app store release, use `make_release.ps1` to package and upload.
