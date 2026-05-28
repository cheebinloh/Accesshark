package com.gkjewels.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.webkit.WebView;
import org.json.JSONObject;
import java.io.BufferedInputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;

/**
 * Checks a remote version.json, downloads the HTML zip if newer,
 * and extracts it to internal storage so the WebView can load it.
 *
 * Remote version.json format (mirrors config/version.json):
 * {
 *   "html_version": "1.0.1",
 *   "html_build": 2,
 *   "html_zip_url": "https://...",
 *   "html_zip_checksum": "sha256:...",
 *   "force_update": false
 * }
 */
public class UpdateManager {

    private static final String TAG = "GKJewels/Update";
    private static final String PREFS_KEY_HTML_VERSION = "html_version";
    private static final String PREFS_KEY_HTML_BUILD   = "html_build";
    private static final int    TIMEOUT_MS = 15_000;

    private final Context context;
    private final WebView webView;
    private final SharedPreferences prefs;
    private final ExecutorService executor;
    private final Handler mainHandler;

    public interface Callback { void onDone(); }

    public UpdateManager(Context context, WebView webView) {
        this.context = context;
        this.webView = webView;
        this.prefs = context.getSharedPreferences("gkjewels_update", Context.MODE_PRIVATE);
        this.executor = Executors.newSingleThreadExecutor();
        this.mainHandler = new Handler(Looper.getMainLooper());
    }

    /** Checks for update; calls callback when ready (updated or not). */
    public void checkAndUpdate(Callback callback) {
        executor.execute(() -> {
            try {
                String versionUrl = getVersionCheckUrl();
                if (versionUrl == null || versionUrl.isEmpty()) {
                    mainHandler.post(callback::onDone);
                    return;
                }

                String remoteJson = fetchString(versionUrl);
                if (remoteJson == null) {
                    mainHandler.post(callback::onDone);
                    return;
                }

                JSONObject remote = new JSONObject(remoteJson);
                String remoteVersion = remote.optString("html_version", "0");
                int remoteBuild = remote.optInt("html_build", 0);
                int localBuild = prefs.getInt(PREFS_KEY_HTML_BUILD, 0);

                if (remoteBuild <= localBuild) {
                    Log.d(TAG, "HTML up-to-date (build " + localBuild + ")");
                    mainHandler.post(callback::onDone);
                    return;
                }

                Log.i(TAG, "New HTML version available: " + remoteVersion + " (build " + remoteBuild + ")");
                String zipUrl = remote.optString("html_zip_url", "");
                String checksum = remote.optString("html_zip_checksum", "");

                if (zipUrl.isEmpty()) {
                    mainHandler.post(callback::onDone);
                    return;
                }

                // Notify JS of download start
                fireProgressEvent("Downloading update...", 0, false);

                File tempZip = new File(context.getCacheDir(), "html_update.zip");
                boolean downloaded = downloadFile(zipUrl, tempZip, (percent) ->
                    fireProgressEvent("Downloading update...", percent, false));

                if (!downloaded) {
                    mainHandler.post(callback::onDone);
                    return;
                }

                // Verify checksum
                if (!checksum.isEmpty() && !verifyChecksum(tempZip, checksum)) {
                    Log.e(TAG, "Checksum mismatch, aborting update");
                    tempZip.delete();
                    mainHandler.post(callback::onDone);
                    return;
                }

                fireProgressEvent("Applying update...", 90, false);

                // Extract zip to internal storage
                File htmlDir = new File(context.getFilesDir(), "html");
                deleteDir(htmlDir);
                htmlDir.mkdirs();
                unzip(tempZip, htmlDir);
                tempZip.delete();

                // Save new version
                prefs.edit()
                    .putString(PREFS_KEY_HTML_VERSION, remoteVersion)
                    .putInt(PREFS_KEY_HTML_BUILD, remoteBuild)
                    .apply();

                Log.i(TAG, "HTML updated to " + remoteVersion);
                fireProgressEvent("Update complete", 100, true);

            } catch (Exception e) {
                Log.e(TAG, "Update failed", e);
            }

            mainHandler.post(callback::onDone);
        });
    }

    // ===== Helpers =====

    private String getVersionCheckUrl() {
        try {
            InputStream is = context.getAssets().open("config/version.json");
            byte[] buf = new byte[is.available()];
            is.read(buf);
            is.close();
            JSONObject cfg = new JSONObject(new String(buf));
            return cfg.optString("version_check_url", "");
        } catch (Exception e) {
            try {
                InputStream is = context.getAssets().open("config/app_config.json");
                byte[] buf = new byte[is.available()];
                is.read(buf);
                is.close();
                JSONObject cfg = new JSONObject(new String(buf));
                JSONObject au = cfg.optJSONObject("auto_update");
                return au != null ? au.optString("version_check_url", "") : "";
            } catch (Exception ex) {
                return "";
            }
        }
    }

    private String fetchString(String urlStr) {
        try {
            HttpURLConnection conn = (HttpURLConnection) new URL(urlStr).openConnection();
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(TIMEOUT_MS);
            conn.connect();
            if (conn.getResponseCode() != 200) return null;
            InputStream is = new BufferedInputStream(conn.getInputStream());
            byte[] buf = new byte[is.available()];
            is.read(buf);
            is.close();
            return new String(buf, "UTF-8");
        } catch (Exception e) {
            Log.e(TAG, "fetchString failed: " + urlStr, e);
            return null;
        }
    }

    interface ProgressListener { void onProgress(int percent); }

    private boolean downloadFile(String urlStr, File dest, ProgressListener listener) {
        try {
            HttpURLConnection conn = (HttpURLConnection) new URL(urlStr).openConnection();
            conn.setConnectTimeout(TIMEOUT_MS);
            conn.setReadTimeout(60_000);
            conn.connect();
            if (conn.getResponseCode() != 200) return false;

            int totalBytes = conn.getContentLength();
            InputStream in = new BufferedInputStream(conn.getInputStream());
            FileOutputStream out = new FileOutputStream(dest);

            byte[] buf = new byte[8192];
            int read;
            long downloaded = 0;
            while ((read = in.read(buf)) != -1) {
                out.write(buf, 0, read);
                downloaded += read;
                if (totalBytes > 0 && listener != null) {
                    listener.onProgress((int) (downloaded * 90 / totalBytes));
                }
            }
            out.close();
            in.close();
            return true;
        } catch (Exception e) {
            Log.e(TAG, "downloadFile failed", e);
            return false;
        }
    }

    private boolean verifyChecksum(File file, String expected) {
        if (!expected.startsWith("sha256:")) return true; // skip if format unknown
        String expectedHash = expected.substring(7);
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            InputStream is = new java.io.FileInputStream(file);
            byte[] buf = new byte[8192];
            int read;
            while ((read = is.read(buf)) != -1) md.update(buf, 0, read);
            is.close();
            byte[] hash = md.digest();
            StringBuilder sb = new StringBuilder();
            for (byte b : hash) sb.append(String.format("%02x", b));
            return sb.toString().equalsIgnoreCase(expectedHash);
        } catch (Exception e) {
            return false;
        }
    }

    private void unzip(File zipFile, File destDir) throws Exception {
        ZipInputStream zis = new ZipInputStream(new BufferedInputStream(
            new java.io.FileInputStream(zipFile)));
        ZipEntry entry;
        while ((entry = zis.getNextEntry()) != null) {
            File out = new File(destDir, entry.getName());
            if (entry.isDirectory()) {
                out.mkdirs();
            } else {
                out.getParentFile().mkdirs();
                FileOutputStream fos = new FileOutputStream(out);
                byte[] buf = new byte[8192];
                int read;
                while ((read = zis.read(buf)) != -1) fos.write(buf, 0, read);
                fos.close();
            }
            zis.closeEntry();
        }
        zis.close();
    }

    private void deleteDir(File dir) {
        if (dir == null || !dir.exists()) return;
        for (File f : dir.listFiles() != null ? dir.listFiles() : new File[0]) {
            if (f.isDirectory()) deleteDir(f); else f.delete();
        }
        dir.delete();
    }

    private void fireProgressEvent(String message, int percent, boolean done) {
        String js = "if(typeof window._nativeBridgeEvent==='function'){" +
            "window._nativeBridgeEvent('update.progress'," +
            "'{\"message\":\"" + message + "\",\"percent\":" + percent + ",\"done\":" + done + "}');}";
        mainHandler.post(() -> webView.evaluateJavascript(js, null));
    }
}
