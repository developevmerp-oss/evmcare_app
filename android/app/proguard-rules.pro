# AWS Chime & WebRTC
-keep class com.amazonaws.** { *; }
-keep class software.amazon.awssdk.** { *; }
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**
-keep class com.xodee.client.audio.audioclient.AudioClient {
    native <methods>;
}

# Telebirr EthiopiaPay SDK
-keep class com.huawei.ethiopia.** { *; }
-dontwarn com.huawei.ethiopia.**

# Gson
-keep class com.google.gson.** { *; }

# SSL / Stripe / Flutter deps warnings
-dontwarn com.google.errorprone.annotations.Immutable
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.jsse.**
-dontwarn org.openjsse.**
-dontwarn com.stripe.android.financialconnections.**
-dontwarn com.stripe.android.pushProvisioning.**
-dontwarn com.google.android.gms.tapandpay.**
-dontwarn com.reactnativestripesdk.pushprovisioning.**
-keep class com.reactnativestripesdk.** { *; }
-dontwarn javax.annotation.**
