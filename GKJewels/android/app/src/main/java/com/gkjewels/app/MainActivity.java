package com.gkjewels.app;

import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.os.Bundle;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.webkit.WebChromeClient;
import android.webkit.ConsoleMessage;
import android.util.Log;
import android.view.View;
import android.view.WindowManager;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import java.io.File;

public class MainActivity extends AppCompatActivity {

    private static final String TAG = "GKJewels";
    private WebView webView;
    private UpdateManager updateManager;

    // Pending deep-link URI received before WebView finished loading
    private Uri pendingDeepLinkUri = null;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        // Edge-to-edge display
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        getWindow().setFlags(
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
        );

        webView = new WebView(this);
        setContentView(webView);

        setupWebView();

        updateManager = new UpdateManager(this, webView);

        // Handle deep link from launch intent
        handleIntent(getIntent());

        // Check for HTML update, then load
        updateManager.checkAndUpdate(() -> loadApp());
    }

    // ===== WebView Setup =====
    private void setupWebView() {
        WebSettings s = webView.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);
        s.setDatabaseEnabled(true);
        s.setAllowFileAccess(true);
        s.setAllowContentAccess(true);
        s.setAllowFileAccessFromFileURLs(true);
        s.setAllowUniversalAccessFromFileURLs(true);
        s.setLoadsImagesAutomatically(true);
        s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
        s.setCacheMode(WebSettings.LOAD_DEFAULT);
        s.setMediaPlaybackRequiresUserGesture(false);

        // Add JS bridge
        webView.addJavascriptInterface(new WebAppInterface(this, webView), "AndroidBridge");

        webView.setWebViewClient(new WebViewClient() {
            @Override
            public void onPageFinished(WebView view, String url) {
                super.onPageFinished(view, url);
                // Deliver pending deep link after page loads
                if (pendingDeepLinkUri != null) {
                    deliverDeepLink(pendingDeepLinkUri);
                    pendingDeepLinkUri = null;
                }
            }
        });

        webView.setWebChromeClient(new WebChromeClient() {
            @Override
            public boolean onConsoleMessage(ConsoleMessage cm) {
                Log.d(TAG + "/JS", cm.message() + " [" + cm.sourceId() + ":" + cm.lineNumber() + "]");
                return true;
            }
        });

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT) {
            WebView.setWebContentsDebuggingEnabled(BuildConfig.DEBUG);
        }
    }

    // ===== Load HTML =====
    private void loadApp() {
        // Prefer updated HTML in internal storage, fall back to assets
        File updatedIndex = new File(getFilesDir(), "html/index.html");
        if (updatedIndex.exists()) {
            webView.loadUrl("file://" + updatedIndex.getAbsolutePath());
        } else {
            webView.loadUrl("file:///android_asset/html/index.html");
        }
    }

    // ===== Deep Link =====
    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        handleIntent(intent);
    }

    private void handleIntent(Intent intent) {
        if (intent == null) return;
        Uri data = intent.getData();
        if (data == null) return;
        if (webView.getUrl() == null) {
            pendingDeepLinkUri = data;
        } else {
            deliverDeepLink(data);
        }
    }

    private void deliverDeepLink(Uri uri) {
        String route = parseRouteFromUri(uri);
        String paramsJson = parseParamsJson(uri);
        String js = "if(typeof window._nativeBridgeEvent==='function'){" +
            "window._nativeBridgeEvent('deeplink','{\"route\":\"" + route + "\"," +
            "\"params\":" + paramsJson + "}');}";
        webView.evaluateJavascript(js, null);
    }

    private String parseRouteFromUri(Uri uri) {
        String path = uri.getPath();
        if (path == null || path.isEmpty() || path.equals("/")) return "home";
        String[] segments = path.split("/");
        return segments.length > 1 ? segments[1] : "home";
    }

    private String parseParamsJson(Uri uri) {
        StringBuilder sb = new StringBuilder("{");
        String path = uri.getPath();
        if (path != null) {
            String[] segments = path.split("/");
            if (segments.length > 2) sb.append("\"id\":\"").append(segments[2]).append("\"");
        }
        for (String key : uri.getQueryParameterNames()) {
            if (sb.length() > 1) sb.append(",");
            sb.append("\"").append(key).append("\":\"").append(uri.getQueryParameter(key)).append("\"");
        }
        sb.append("}");
        return sb.toString();
    }

    // ===== Lifecycle =====
    @Override
    public void onBackPressed() {
        if (webView.canGoBack()) {
            webView.evaluateJavascript("App.goBack()", null);
        } else {
            super.onBackPressed();
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        webView.onResume();
    }

    @Override
    protected void onPause() {
        super.onPause();
        webView.onPause();
    }

    @Override
    protected void onDestroy() {
        if (webView != null) {
            webView.destroy();
        }
        super.onDestroy();
    }
}
