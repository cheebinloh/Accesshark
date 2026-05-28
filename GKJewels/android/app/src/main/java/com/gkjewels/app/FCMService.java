package com.gkjewels.app;

import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.net.Uri;
import android.os.Build;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import org.json.JSONObject;

public class FCMService extends FirebaseMessagingService {

    private static final String TAG = "GKJewels/FCM";
    private static final String CHANNEL_ID = "gkjewels_default";
    private static final String CHANNEL_NAME = "GK Jewels Notifications";

    @Override
    public void onCreate() {
        super.onCreate();
        createNotificationChannel();
    }

    /** Called when a new FCM token is generated. */
    @Override
    public void onNewToken(String token) {
        Log.d(TAG, "New FCM token: " + token);
        // Save token for the JS bridge to retrieve
        getSharedPreferences("gkjewels_update", Context.MODE_PRIVATE)
            .edit().putString("fcm_token", token).apply();
        // TODO: Send token to your API server
        // sendTokenToServer(token);
    }

    /** Called when a message is received while the app is in the foreground. */
    @Override
    public void onMessageReceived(RemoteMessage message) {
        Log.d(TAG, "FCM message received from: " + message.getFrom());

        String title = "";
        String body = "";
        String deepLink = null;

        // Notification payload (shown automatically when app is in background)
        if (message.getNotification() != null) {
            title = message.getNotification().getTitle() != null
                ? message.getNotification().getTitle() : "";
            body = message.getNotification().getBody() != null
                ? message.getNotification().getBody() : "";
        }

        // Data payload
        if (message.getData().size() > 0) {
            if (message.getData().containsKey("title")) title = message.getData().get("title");
            if (message.getData().containsKey("body"))  body  = message.getData().get("body");
            deepLink = message.getData().get("deeplink");
        }

        // Show system notification
        showNotification(title, body, deepLink);
    }

    // ===== Show notification =====
    private void showNotification(String title, String body, String deepLink) {
        int notifId = (int) System.currentTimeMillis();

        // Build intent (deep link or launcher)
        Intent intent;
        if (deepLink != null && !deepLink.isEmpty()) {
            intent = new Intent(Intent.ACTION_VIEW, Uri.parse(deepLink));
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        } else {
            intent = new Intent(this, MainActivity.class);
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        }
        intent.setPackage(getPackageName());

        int piFlags = Build.VERSION.SDK_INT >= Build.VERSION_CODES.M
            ? PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE
            : PendingIntent.FLAG_UPDATE_CURRENT;
        PendingIntent pendingIntent = PendingIntent.getActivity(this, notifId, intent, piFlags);

        NotificationCompat.Builder builder = new NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title.isEmpty() ? getString(R.string.app_name) : title)
            .setContentText(body)
            .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setContentIntent(pendingIntent)
            .setColor(getResources().getColor(R.color.gold, null));

        NotificationManager nm = (NotificationManager) getSystemService(NOTIFICATION_SERVICE);
        if (nm != null) nm.notify(notifId, builder.build());
    }

    // ===== Notification Channel (required Android 8+) =====
    private void createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel channel = new NotificationChannel(
                CHANNEL_ID, CHANNEL_NAME, NotificationManager.IMPORTANCE_HIGH);
            channel.setDescription(getString(R.string.channel_desc));
            channel.enableVibration(true);
            NotificationManager nm = getSystemService(NotificationManager.class);
            if (nm != null) nm.createNotificationChannel(channel);
        }
    }
}
