package com.gkjewels.app;

import android.content.ClipboardManager;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.os.VibrationEffect;
import android.os.Vibrator;
import android.webkit.JavascriptInterface;
import android.webkit.WebView;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * JS ↔ Android bridge.
 * JS calls: window.AndroidBridge.postMessage(jsonString)
 * We resolve back via: webView.evaluateJavascript("window._nativeBridgeCallback(id, success, payload)")
 */
public class WebAppInterface {

    private final Context context;
    private final WebView webView;
    private final SharedPreferences prefs;

    public WebAppInterface(Context context, WebView webView) {
        this.context = context;
        this.webView = webView;
        this.prefs = context.getSharedPreferences("gkjewels_store", Context.MODE_PRIVATE);
    }

    @JavascriptInterface
    public void postMessage(String jsonStr) {
        try {
            JSONObject msg = new JSONObject(jsonStr);
            String action = msg.getString("action");
            JSONObject data = msg.optJSONObject("data");
            String callbackId = msg.optString("callbackId", "");
            dispatch(action, data, callbackId);
        } catch (JSONException e) {
            e.printStackTrace();
        }
    }

    private void dispatch(String action, JSONObject data, String callbackId) {
        switch (action) {
            case "push.requestPermission": handlePushPermission(callbackId); break;
            case "push.getToken":          handleGetPushToken(callbackId); break;
            case "push.subscribeTopic":    handleSubscribeTopic(data, callbackId); break;
            case "push.unsubscribeTopic":  handleUnsubscribeTopic(data, callbackId); break;
            case "navigation.openExternal":handleOpenExternal(data, callbackId); break;
            case "navigation.share":       handleShare(data, callbackId); break;
            case "navigation.getDeepLinkData": handleGetDeepLinkData(callbackId); break;
            case "storage.set":            handleStorageSet(data, callbackId); break;
            case "storage.get":            handleStorageGet(data, callbackId); break;
            case "storage.remove":         handleStorageRemove(data, callbackId); break;
            case "device.getInfo":         handleDeviceInfo(callbackId); break;
            case "app.getVersion":         handleAppVersion(callbackId); break;
            case "update.check":           handleUpdateCheck(callbackId); break;
            case "ui.setStatusBarColor":   handleStatusBarColor(data, callbackId); break;
            case "ui.vibrate":             handleVibrate(data, callbackId); break;
            case "ui.toast":               resolve(callbackId, true, "{}"); break;
            case "ui.setBadgeCount":       resolve(callbackId, true, "{}"); break;
            default:                       resolve(callbackId, false, "\"Unknown action: " + action + "\"");
        }
    }

    // ===== Push =====
    private void handlePushPermission(String cbId) {
        // Android 13+ runtime permission is requested from FCMService / MainActivity
        // Here we just return the current token if available
        String token = prefs.getString("fcm_token", "");
        resolve(cbId, true, "{\"granted\":true,\"token\":\"" + token + "\"}");
    }

    private void handleGetPushToken(String cbId) {
        String token = prefs.getString("fcm_token", "");
        resolve(cbId, true, "{\"token\":\"" + token + "\"}");
    }

    private void handleSubscribeTopic(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String topic = data.optString("topic", "");
        com.google.firebase.messaging.FirebaseMessaging.getInstance().subscribeToTopic(topic);
        resolve(cbId, true, "{}");
    }

    private void handleUnsubscribeTopic(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String topic = data.optString("topic", "");
        com.google.firebase.messaging.FirebaseMessaging.getInstance().unsubscribeFromTopic(topic);
        resolve(cbId, true, "{}");
    }

    // ===== Navigation =====
    private void handleOpenExternal(JSONObject data, String cbId) {
        String url = data != null ? data.optString("url", "") : "";
        if (!url.isEmpty()) {
            Intent intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
            context.startActivity(intent);
        }
        resolve(cbId, true, "{}");
    }

    private void handleShare(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String title = data.optString("title", "");
        String text = data.optString("text", "");
        String url = data.optString("url", "");
        Intent shareIntent = new Intent(Intent.ACTION_SEND);
        shareIntent.setType("text/plain");
        shareIntent.putExtra(Intent.EXTRA_SUBJECT, title);
        shareIntent.putExtra(Intent.EXTRA_TEXT, text + (url.isEmpty() ? "" : "\n" + url));
        Intent chooser = Intent.createChooser(shareIntent, "Share via");
        chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        context.startActivity(chooser);
        resolve(cbId, true, "{}");
    }

    private void handleGetDeepLinkData(String cbId) {
        // Deep link data is delivered as an event from MainActivity; return empty here
        resolve(cbId, true, "{}");
    }

    // ===== Storage =====
    private void handleStorageSet(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String key = data.optString("key", "");
        String value = data.optString("value", "");
        prefs.edit().putString(key, value).apply();
        resolve(cbId, true, "{}");
    }

    private void handleStorageGet(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String key = data.optString("key", "");
        String value = prefs.getString(key, "");
        resolve(cbId, true, "{\"value\":" + JSONObject.quote(value) + "}");
    }

    private void handleStorageRemove(JSONObject data, String cbId) {
        if (data == null) { resolve(cbId, false, "\"No data\""); return; }
        String key = data.optString("key", "");
        prefs.edit().remove(key).apply();
        resolve(cbId, true, "{}");
    }

    // ===== Device =====
    private void handleDeviceInfo(String cbId) {
        try {
            JSONObject info = new JSONObject();
            info.put("platform", "android");
            info.put("os_version", Build.VERSION.RELEASE);
            info.put("device_model", Build.MODEL);
            info.put("app_version", BuildConfig.VERSION_NAME);
            info.put("app_build", BuildConfig.VERSION_CODE);
            resolve(cbId, true, info.toString());
        } catch (JSONException e) {
            resolve(cbId, false, "\"" + e.getMessage() + "\"");
        }
    }

    private void handleAppVersion(String cbId) {
        try {
            JSONObject v = new JSONObject();
            v.put("app_version", BuildConfig.VERSION_NAME);
            v.put("app_build", BuildConfig.VERSION_CODE);
            resolve(cbId, true, v.toString());
        } catch (JSONException e) {
            resolve(cbId, false, "\"" + e.getMessage() + "\"");
        }
    }

    private void handleUpdateCheck(String cbId) {
        // UpdateManager handles this proactively on launch; manual trigger resolves immediately
        resolve(cbId, true, "{\"status\":\"ok\"}");
    }

    // ===== UI =====
    private void handleStatusBarColor(JSONObject data, String cbId) {
        // Implement status bar color change on main thread if needed
        resolve(cbId, true, "{}");
    }

    private void handleVibrate(JSONObject data, String cbId) {
        Vibrator v = (Vibrator) context.getSystemService(Context.VIBRATOR_SERVICE);
        if (v != null && v.hasVibrator()) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createOneShot(50, VibrationEffect.DEFAULT_AMPLITUDE));
            } else {
                v.vibrate(50);
            }
        }
        resolve(cbId, true, "{}");
    }

    // ===== Resolve helper =====
    private void resolve(String callbackId, boolean success, String payloadJson) {
        if (callbackId == null || callbackId.isEmpty()) return;
        final String js = "window._nativeBridgeCallback('" + callbackId + "'," +
            success + "," + payloadJson + ")";
        webView.post(() -> webView.evaluateJavascript(js, null));
    }
}
