package com.evmcare.evmcare_flutter

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Base64
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import android.widget.Toast
import androidx.activity.OnBackPressedCallback
import androidx.appcompat.app.AlertDialog
import androidx.appcompat.app.AppCompatActivity
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import com.amazonaws.services.chime.sdk.meetings.audiovideo.AudioVideoFacade
import com.amazonaws.services.chime.sdk.meetings.audiovideo.AudioVideoObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.DefaultVideoRenderView
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.RemoteVideoSource
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoScalingType
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileState
import com.amazonaws.services.chime.sdk.meetings.session.Attendee
import com.amazonaws.services.chime.sdk.meetings.session.CreateAttendeeResponse
import com.amazonaws.services.chime.sdk.meetings.session.CreateMeetingResponse
import com.amazonaws.services.chime.sdk.meetings.session.DefaultMeetingSession
import com.amazonaws.services.chime.sdk.meetings.session.MediaPlacement
import com.amazonaws.services.chime.sdk.meetings.session.Meeting
import com.amazonaws.services.chime.sdk.meetings.session.MeetingSessionConfiguration
import com.amazonaws.services.chime.sdk.meetings.session.MeetingSessionStatus
import com.amazonaws.services.chime.sdk.meetings.utils.logger.ConsoleLogger
import com.amazonaws.services.chime.sdk.meetings.utils.logger.LogLevel
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Exact Kotlin port of Android `VideoCallActivity.java` using AWS Chime SDK 0.25.3.
 */
class ChimeVideoCallActivity : AppCompatActivity() {

    companion object {
        private const val TAG = "ChimeActivity"
        private const val AUDIO_PERMISSION_CODE = 101
        private const val BASE_URL = "https://api.evmcare.com/EVMCare-0.0.1/"
        var instance: ChimeVideoCallActivity? = null
    }

    private var meetingSession: DefaultMeetingSession? = null
    private var audioVideo: AudioVideoFacade? = null
    private lateinit var localVideoView: DefaultVideoRenderView
    private lateinit var remoteVideoView: DefaultVideoRenderView
    private lateinit var tvDoctorName: TextView
    private lateinit var tvWaitingDoctor: TextView
    private lateinit var btnMute: ImageButton
    private lateinit var btnVideo: ImageButton
    private lateinit var btnEndCall: ImageButton

    private var isMuted = false
    private var isVideoOn = true
    private var localTileId: Int? = null
    private var isSlowInternetDialogShowing = false
    private var slowInternetDialog: AlertDialog? = null
    private val internetCheckHandler = Handler(Looper.getMainLooper())
    private val mainHandler = Handler(Looper.getMainLooper())
    private var token: String = ""
    private var meetingId: String = ""

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        token = intent.getStringExtra("TOKEN") ?: ""
        meetingId = intent.getStringExtra("MEETING_ID") ?: ""

        buildUi()

        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                endCall()
            }
        })

        if (!hasPermissions()) {
            requestPermissions()
            return
        }

        startInternetSpeedMonitoring()
        createMeetingSession()
        setupControls()
        instance = this
    }

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP,
        value.toFloat(),
        resources.displayMetrics
    ).toInt()

    private fun buildUi() {
        val root = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        val splitLayout = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            weightSum = 10f
        }

        val remoteContainer = FrameLayout(this)
        remoteVideoView = DefaultVideoRenderView(this)
        tvWaitingDoctor = TextView(this).apply {
            text = "Waiting..."
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(16), dp(16), dp(16))
            visibility = View.VISIBLE
        }
        remoteContainer.addView(
            remoteVideoView,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT)
        )
        remoteContainer.addView(
            tvWaitingDoctor,
            FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER)
        )

        localVideoView = DefaultVideoRenderView(this)

        splitLayout.addView(remoteContainer, LinearLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, 0, 5f))
        splitLayout.addView(localVideoView, LinearLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, 0, 5f))
        root.addView(splitLayout, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))

        tvDoctorName = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(20), dp(10), dp(20), dp(10))
            elevation = dp(6).toFloat()
            setShadowLayer(2f, 1f, 1f, Color.BLACK)
        }
        val doctorParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.TOP or Gravity.START
        ).apply {
            topMargin = dp(16)
            marginStart = dp(10)
        }
        root.addView(tvDoctorName, doctorParams)

        val controls = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(16), dp(16), dp(16))
        }

        val btnPad = dp(16)
        btnMute = ImageButton(this).apply {
            setImageResource(R.drawable.icon_speaker_on)
            setBackgroundResource(R.drawable.rounded_background)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            setPadding(btnPad, btnPad, btnPad, btnPad)
            contentDescription = "Mute/Unmute"
        }
        btnVideo = ImageButton(this).apply {
            setImageResource(R.drawable.video)
            setBackgroundResource(R.drawable.rounded_background)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            setPadding(btnPad, btnPad, btnPad, btnPad)
            contentDescription = "Video On/Off"
        }
        btnEndCall = ImageButton(this).apply {
            setImageResource(R.drawable.ic_call_24px)
            setBackgroundResource(R.drawable.round_box_red)
            scaleType = ImageView.ScaleType.CENTER_INSIDE
            setPadding(btnPad, btnPad, btnPad, btnPad)
            contentDescription = "End Call"
        }

        val btnSize = dp(60)
        val muteParams = LinearLayout.LayoutParams(btnSize, btnSize).apply {
            marginEnd = dp(24)
        }
        val videoParams = LinearLayout.LayoutParams(btnSize, btnSize).apply {
            marginEnd = dp(24)
        }
        val endParams = LinearLayout.LayoutParams(btnSize, btnSize)

        controls.addView(btnMute, muteParams)
        controls.addView(btnVideo, videoParams)
        controls.addView(btnEndCall, endParams)

        val controlsParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.BOTTOM
        ).apply {
            bottomMargin = dp(20)
        }
        root.addView(controls, controlsParams)

        ViewCompat.setOnApplyWindowInsetsListener(root) { _, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            (tvDoctorName.layoutParams as FrameLayout.LayoutParams).topMargin = bars.top + dp(16)
            tvDoctorName.requestLayout()
            (controls.layoutParams as FrameLayout.LayoutParams).bottomMargin = bars.bottom + dp(20)
            controls.requestLayout()
            insets
        }

        setContentView(root)
    }

    private fun hasPermissions(): Boolean {
        val audio = ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
        val camera = ContextCompat.checkSelfPermission(this, Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
        return audio && camera
    }

    private fun requestPermissions() {
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO, Manifest.permission.CAMERA),
            AUDIO_PERMISSION_CODE
        )
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == AUDIO_PERMISSION_CODE && grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }) {
            startInternetSpeedMonitoring()
            createMeetingSession()
            setupControls()
            instance = this
        } else {
            Toast.makeText(this, "Camera and Audio permissions are required", Toast.LENGTH_SHORT).show()
            finish()
        }
    }

    private fun createMeetingSession() {
        val mediaPlacement = MediaPlacement(
            intent.getStringExtra("AUDIO_FALLBACK_URL") ?: "",
            intent.getStringExtra("AUDIO_HOST_URL") ?: "",
            intent.getStringExtra("SIGNALING_URL") ?: "",
            intent.getStringExtra("TURN_CONTROL_URL") ?: ""
        )

        val meeting = Meeting(
            intent.getStringExtra("EXTERNAL_MEETING_ID") ?: "",
            mediaPlacement,
            intent.getStringExtra("MEDIA_REGION") ?: "us-east-1",
            meetingId
        )

        val attendee = Attendee(
            intent.getStringExtra("ATTENDEE_ID") ?: "",
            "",
            intent.getStringExtra("JOIN_TOKEN") ?: ""
        )

        val configuration = MeetingSessionConfiguration(
            CreateMeetingResponse(meeting),
            CreateAttendeeResponse(attendee)
        )

        meetingSession = DefaultMeetingSession(
            configuration,
            ConsoleLogger(LogLevel.INFO),
            applicationContext
        )

        audioVideo = meetingSession?.audioVideo
        addAudioVideoObserver()
        addVideoTileObserver()
        audioVideo?.start()
    }

    private fun setupControls() {
        val doctorName = intent.getStringExtra("DOCTOR_NAME") ?: ""
        if (doctorName.isNotEmpty()) {
            tvDoctorName.text = doctorName
        } else {
            tvDoctorName.visibility = View.GONE
        }

        btnMute.setOnClickListener {
            val av = audioVideo ?: return@setOnClickListener
            isMuted = !isMuted
            if (isMuted) {
                av.realtimeLocalMute()
                btnMute.setImageResource(R.drawable.icon_speaker_off)
                Toast.makeText(this, "Muted", Toast.LENGTH_SHORT).show()
            } else {
                av.realtimeLocalUnmute()
                btnMute.setImageResource(R.drawable.icon_speaker_on)
                Toast.makeText(this, "Unmuted", Toast.LENGTH_SHORT).show()
            }
        }

        btnVideo.setOnClickListener {
            val av = audioVideo ?: return@setOnClickListener
            if (isVideoOn) {
                av.stopLocalVideo()
                localTileId?.let {
                    av.unbindVideoView(it)
                    localTileId = null
                }
                btnVideo.setImageResource(R.drawable.video_off)
                Toast.makeText(this, "Video Off", Toast.LENGTH_SHORT).show()
            } else {
                av.startLocalVideo()
                btnVideo.setImageResource(R.drawable.video)
                Toast.makeText(this, "Video On", Toast.LENGTH_SHORT).show()
            }
            isVideoOn = !isVideoOn
        }

        btnEndCall.setOnClickListener { endCall() }
    }

    private fun endCall() {
        AlertDialog.Builder(this)
            .setTitle("End Call")
            .setMessage("Are you sure, you want to leave the Video Consultation?")
            .setCancelable(false)
            .setPositiveButton("OK") { _, _ ->
                callEndVideoApiAndFinish()
            }
            .setNegativeButton("Cancel") { dialog, _ ->
                dialog.dismiss()
            }
            .show()
    }

    private fun callEndVideoApiAndFinish() {
        Executors.newSingleThreadExecutor().execute {
            try {
                val url = URL("${BASE_URL}api/v1/video/end/patient?meetingId=$meetingId")
                val conn = (url.openConnection() as HttpURLConnection).apply {
                    requestMethod = "POST"
                    doOutput = true
                    val basic = Base64.encodeToString("admin:admin123".toByteArray(), Base64.NO_WRAP)
                    setRequestProperty("Accept", "application/json")
                    setRequestProperty("Content-Type", "application/json")
                    setRequestProperty("Authorization", "Basic $basic")
                    setRequestProperty("X-API-KEY", "Bearer $token")
                    setRequestProperty("RequestType", "Patient")
                }
                conn.outputStream.use { it.write("{}".toByteArray()) }
                conn.responseCode
                conn.disconnect()
            } catch (e: Exception) {
                Log.e(TAG, "Error End call API: ${e.message}")
            } finally {
                mainHandler.post {
                    try {
                        meetingSession?.audioVideo?.stop()
                    } catch (_: Exception) {}
                    finish()
                }
            }
        }
    }

    private fun addAudioVideoObserver() {
        audioVideo?.addAudioVideoObserver(object : AudioVideoObserver {
            override fun onCameraSendAvailabilityUpdated(available: Boolean) {}
            override fun onRemoteVideoSourceAvailable(sources: List<RemoteVideoSource>) {}
            override fun onRemoteVideoSourceUnavailable(sources: List<RemoteVideoSource>) {}
            override fun onVideoSessionStopped(sessionStatus: MeetingSessionStatus) {}
            override fun onVideoSessionStarted(sessionStatus: MeetingSessionStatus) {}
            override fun onVideoSessionStartedConnecting() {}
            override fun onConnectionBecamePoor() {}
            override fun onConnectionRecovered() {}
            override fun onAudioSessionStopped(sessionStatus: MeetingSessionStatus) {}
            override fun onAudioSessionDropped() {}
            override fun onAudioSessionCancelledReconnect() {}

            override fun onAudioSessionStartedConnecting(reconnecting: Boolean) {
                audioVideo?.realtimeLocalUnmute()
                isMuted = false
                runOnUiThread { btnMute.setImageResource(R.drawable.icon_speaker_on) }
            }

            override fun onAudioSessionStarted(reconnecting: Boolean) {
                audioVideo?.startLocalVideo()
                audioVideo?.startRemoteVideo()
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                audioManager?.apply {
                    mode = AudioManager.MODE_IN_COMMUNICATION
                    isSpeakerphoneOn = true
                }
            }
        })
    }

    private fun addVideoTileObserver() {
        audioVideo?.addVideoTileObserver(object : VideoTileObserver {
            override fun onVideoTileAdded(tileState: VideoTileState) {
                if (tileState.isLocalTile) {
                    localTileId = tileState.tileId
                    localVideoView.mirror = true
                    localVideoView.scalingType = VideoScalingType.AspectFill
                    audioVideo?.bindVideoView(localVideoView, tileState.tileId)
                } else {
                    remoteVideoView.scalingType = VideoScalingType.AspectFit
                    audioVideo?.bindVideoView(remoteVideoView, tileState.tileId)
                    runOnUiThread { tvWaitingDoctor.visibility = View.GONE }
                }
            }

            override fun onVideoTileRemoved(tileState: VideoTileState) {
                audioVideo?.unbindVideoView(tileState.tileId)
                if (tileState.isLocalTile) {
                    localTileId = null
                } else {
                    runOnUiThread {
                        tvWaitingDoctor.text = "Video paused"
                        tvWaitingDoctor.visibility = View.VISIBLE
                    }
                }
            }

            override fun onVideoTilePaused(tileState: VideoTileState) {
                if (!tileState.isLocalTile) {
                    runOnUiThread {
                        tvWaitingDoctor.text = "Video paused"
                        tvWaitingDoctor.visibility = View.VISIBLE
                    }
                }
            }

            override fun onVideoTileResumed(tileState: VideoTileState) {
                if (!tileState.isLocalTile) {
                    runOnUiThread { tvWaitingDoctor.visibility = View.GONE }
                }
            }

            override fun onVideoTileSizeChanged(tileState: VideoTileState) {}
        })
    }

    private fun isInternetSlow(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return true
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return true
        return caps.linkDownstreamBandwidthKbps < 2000 || caps.linkUpstreamBandwidthKbps < 2000
    }

    private fun startInternetSpeedMonitoring() {
        internetCheckHandler.postDelayed(object : Runnable {
            override fun run() {
                if (isInternetSlow()) {
                    runOnUiThread {
                        if (!isSlowInternetDialogShowing && !isFinishing) {
                            isSlowInternetDialogShowing = true
                            slowInternetDialog = AlertDialog.Builder(this@ChimeVideoCallActivity)
                                .setTitle("Poor Internet Connection")
                                .setMessage("Your internet speed is slow. Video and audio quality may be affected.")
                                .setCancelable(true)
                                .setPositiveButton("OK") { d, _ -> d.dismiss() }
                                .create()
                            slowInternetDialog?.show()
                        }
                    }
                } else {
                    runOnUiThread {
                        slowInternetDialog?.dismiss()
                        isSlowInternetDialogShowing = false
                    }
                }
                internetCheckHandler.postDelayed(this, 10000)
            }
        }, 3000)
    }

    fun showCallEndDialog(message: String?) {
        runOnUiThread {
            if (isFinishing) return@runOnUiThread
            AlertDialog.Builder(this)
                .setTitle("Appointment Completed")
                .setMessage(message ?: "Doctor has completed the appointment.")
                .setCancelable(false)
                .setPositiveButton("OK") { dialog, _ ->
                    dialog.dismiss()
                    setResult(RESULT_OK)
                    finish()
                }
                .show()
        }
    }

    override fun onResume() {
        super.onResume()
        instance = this
    }

    override fun onDestroy() {
        if (instance === this) {
            instance = null
        }
        super.onDestroy()
        internetCheckHandler.removeCallbacksAndMessages(null)
        mainHandler.removeCallbacksAndMessages(null)
        try {
            localTileId?.let { audioVideo?.unbindVideoView(it) }
            audioVideo?.stop()
        } catch (_: Exception) {}
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        audioManager?.apply {
            mode = AudioManager.MODE_NORMAL
            isSpeakerphoneOn = false
        }
    }
}
