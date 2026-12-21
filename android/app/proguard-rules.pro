# Preserve source file, line numbers, signatures, and annotations for crash reporting,
# Gson serialization, and reflection-based plugins.
-keepattributes SourceFile,LineNumberTable
-keepattributes *Annotation*
-keepattributes Signature
-keepattributes InnerClasses,EnclosingMethod

# App native Kotlin activities, channels, and receivers
-keep class com.evmcare.evmcare_flutter.** { *; }

# AWS Chime SDK, WebRTC, and native JNI audio/video renderers (TextureRenderView / VideoClient)
-keep class com.amazonaws.** { *; }
-keep class software.amazon.awssdk.** { *; }
-keep class com.xodee.** { *; }
-keepclasseswithmembernames class com.xodee.** {
    native <methods>;
}
-keep class org.webrtc.** { *; }
-keepclasseswithmembernames class org.webrtc.** {
    native <methods>;
}
-dontwarn org.webrtc.**
-dontwarn com.xodee.**
-dontwarn com.amazonaws.**

# Telebirr EthiopiaPay SDK
-keep class com.huawei.ethiopia.** { *; }
-dontwarn com.huawei.ethiopia.**

# Flutter Local Notifications & Gson (scheduled notifications / timezone / JSON)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# Image Cropper (UCrop) & AndroidX / Material
-keep class com.yalantis.ucrop.** { *; }
-dontwarn com.yalantis.ucrop.**
-keep class androidx.appcompat.** { *; }
-keep class com.google.android.material.** { *; }

# Firebase, Google Play Core (in_app_update), & WebView JS bridge
-keep class com.google.firebase.** { *; }
-keep class com.google.android.play.core.** { *; }
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}

# SSL / OkHttp / Flutter plugin warnings
-dontwarn com.google.errorprone.annotations.Immutable
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.jsse.**
-dontwarn org.openjsse.**
-dontwarn javax.annotation.**
-dontwarn okhttp3.**
-dontwarn okio.**
