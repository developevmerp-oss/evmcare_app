package com.evmcare.evmcare_flutter

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import android.os.Bundle
import com.huawei.ethiopia.pay.sdk.api.core.data.PayInfo
import com.huawei.ethiopia.pay.sdk.api.core.utils.PaymentManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val chimeChannel = "com.evmcare.patient/chime"
    private val telebirrChannel = "com.evmcare.patient/telebirr"
    private val chimeCallRequestCode = 9041
    private var pendingCallResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ensureNotificationChannel()
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NOTIFICATION_SERVICE) as? NotificationManager ?: return
            val soundUri = Uri.parse("android.resource://$packageName/${R.raw.custom_sound_notification}")
            val audioAttrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            for (id in listOf("evmcare_high_channel", "notification_channel")) {
                val ch = NotificationChannel(
                    id,
                    "EVM Care Notifications",
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Appointment and health alerts"
                    enableVibration(true)
                    vibrationPattern = longArrayOf(1000, 1000, 1000, 1000, 1000)
                    setSound(soundUri, audioAttrs)
                }
                manager.createNotificationChannel(ch)
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, chimeChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startVideoCall" -> {
                        val intent = Intent(this, ChimeVideoCallActivity::class.java).apply {
                            putExtra("MEETING_ID", call.argument<String>("meetingId") ?: "")
                            putExtra("EXTERNAL_MEETING_ID", call.argument<String>("externalMeetingId") ?: "")
                            putExtra("MEDIA_REGION", call.argument<String>("mediaRegion") ?: "")
                            putExtra("AUDIO_HOST_URL", call.argument<String>("audioHostUrl") ?: "")
                            putExtra("AUDIO_FALLBACK_URL", call.argument<String>("audioFallbackUrl") ?: "")
                            putExtra("SIGNALING_URL", call.argument<String>("signalingUrl") ?: "")
                            putExtra("TURN_CONTROL_URL", call.argument<String>("turnControlUrl") ?: "")
                            putExtra("ATTENDEE_ID", call.argument<String>("attendeeId") ?: "")
                            putExtra("JOIN_TOKEN", call.argument<String>("joinToken") ?: "")
                            putExtra("DOCTOR_NAME", call.argument<String>("doctorName") ?: "")
                            putExtra("PATIENT_NAME", call.argument<String>("patientName") ?: "You")
                            putExtra("TOKEN", call.argument<String>("token") ?: "")
                        }
                        pendingCallResult?.success(false)
                        pendingCallResult = result
                        @Suppress("DEPRECATION")
                        startActivityForResult(intent, chimeCallRequestCode)
                    }
                    "showCallEndDialog" -> {
                        val message = call.argument<String>("message")
                        val active = ChimeVideoCallActivity.instance
                        if (active != null && !active.isFinishing) {
                            active.showCallEndDialog(message)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, telebirrChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startPayment" -> {
                        val receiveCode = call.argument<String>("receiveCode") ?: ""
                        val appId = call.argument<String>("appId") ?: "1389986803404806"
                        val shortCode = call.argument<String>("shortCode") ?: "514384"
                        if (receiveCode.isEmpty()) {
                            result.error("INVALID_CODE", "Empty receiveCode", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val payInfo = PayInfo.Builder()
                                .setAppId(appId)
                                .setShortCode(shortCode)
                                .setReceiveCode(receiveCode)
                                .build()
                            var replied = false
                            PaymentManager.getInstance().setPayCallback { code, errMsg ->
                                if (!replied) {
                                    replied = true
                                    result.success(mapOf("code" to code, "error" to (errMsg ?: "")))
                                }
                            }
                            PaymentManager.getInstance().pay(this, payInfo)
                        } catch (e: Exception) {
                            result.error("TELEBIRR_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == chimeCallRequestCode) {
            pendingCallResult?.success(resultCode == RESULT_OK)
            pendingCallResult = null
        }
    }
}
