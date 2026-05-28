# GK Jewels ProGuard rules

# Keep WebView JS bridge
-keepclassmembers class com.gkjewels.app.WebAppInterface {
    @android.webkit.JavascriptInterface <methods>;
}

# Keep all model/data classes (add your API models here)
# -keep class com.gkjewels.app.model.** { *; }

# Firebase / FCM
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }

# OkHttp / Retrofit (add if used later)
# -dontwarn okhttp3.**
# -keep class retrofit2.** { *; }

# Keep BuildConfig
-keep class com.gkjewels.app.BuildConfig { *; }
