package com.evmcare.evmcare_flutter

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Base64
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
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

    private enum class PipCorner {
        TOP_LEFT,
        TOP_RIGHT,
        BOTTOM_LEFT,
        BOTTOM_RIGHT,
    }

    private var meetingSession: DefaultMeetingSession? = null
    private var audioVideo: AudioVideoFacade? = null
    private lateinit var rootLayout: FrameLayout
    private lateinit var fullVideoSlot: FrameLayout
    private lateinit var pipVideoSlot: FrameLayout
    private lateinit var pipContainer: FrameLayout
    private lateinit var controlsBar: LinearLayout
    private lateinit var tvDoctorName: TextView
    private lateinit var tvWaitingDoctor: TextView
    private lateinit var tvFullStatusOverlay: TextView
    private lateinit var tvPipStatusOverlay: TextView
    private lateinit var btnMute: ImageButton
    private lateinit var btnVideo: ImageButton
    private lateinit var btnEndCall: ImageButton

    private var isMuted = false
    private var isVideoOn = true
    private var isSwapped = false
    private var isRemotePaused = false
    private var localTileId: Int? = null
    private var remoteTileId: Int? = null
    private var fullBoundTileId: Int? = null
    private var pipBoundTileId: Int? = null
    private var lastSwapElapsedMs = 0L
    private var pipCorner = PipCorner.TOP_RIGHT
    private var isDraggingPip = false
    private var hasPositionedPip = false
    private var safeTopInset = 0
    private var safeBottomInset = 0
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

    @SuppressLint("ClickableViewAccessibility")
    private fun buildUi() {
        rootLayout = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        // 1. Full-screen background video slot (Doctor by default; Patient when swapped)
        fullVideoSlot = FrameLayout(this)
        rootLayout.addView(
            fullVideoSlot,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        // Centered status overlays on top of full-screen SurfaceView
        tvFullStatusOverlay = TextView(this).apply {
            text = "Video Off"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#18222D"))
            setPadding(dp(20), dp(14), dp(20), dp(14))
            visibility = View.GONE
        }
        rootLayout.addView(
            tvFullStatusOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        tvWaitingDoctor = TextView(this).apply {
            text = "Waiting..."
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setPadding(dp(16), dp(16), dp(16), dp(16))
            visibility = View.VISIBLE
        }
        rootLayout.addView(
            tvWaitingDoctor,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER
            )
        )

        // 2. Top doctor name label
        tvDoctorName = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            setPadding(dp(16), dp(8), dp(16), dp(8))
            elevation = dp(6).toFloat()
            setShadowLayer(3f, 1f, 1f, Color.BLACK)
        }
        val doctorParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.TOP or Gravity.START
        ).apply {
            topMargin = dp(16)
            marginStart = dp(10)
        }
        rootLayout.addView(tvDoctorName, doctorParams)

        // 3. WhatsApp-style floating draggable & tappable PiP window (Patient by default)
        val pipBorderInset = dp(2)
        pipContainer = FrameLayout(this).apply {
            setPadding(pipBorderInset, pipBorderInset, pipBorderInset, pipBorderInset)
        }
        pipVideoSlot = FrameLayout(this)
        pipContainer.addView(
            pipVideoSlot,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        tvPipStatusOverlay = TextView(this).apply {
            text = "Video Off"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#18222D"))
            setPadding(dp(8), dp(8), dp(8), dp(8))
            visibility = View.GONE
        }
        pipContainer.addView(
            tvPipStatusOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        val pipBorderOverlay = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(10).toFloat()
                setColor(Color.TRANSPARENT)
                setStroke(dp(2), Color.argb(220, 255, 255, 255))
            }
        }
        pipContainer.addView(
            pipBorderOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        val pipParams = FrameLayout.LayoutParams(dp(112), dp(160))
        rootLayout.addView(pipContainer, pipParams)

        // 4. Bottom call controls bar
        val controlsBg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(36).toFloat()
            setColor(Color.argb(145, 0, 0, 0))
        }
        controlsBar = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER
            background = controlsBg
            elevation = dp(8).toFloat()
            setPadding(dp(22), dp(12), dp(22), dp(12))
        }

        val btnPad = dp(15)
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

        val btnSize = dp(56)
        val muteParams = LinearLayout.LayoutParams(btnSize, btnSize).apply {
            marginEnd = dp(22)
        }
        val videoParams = LinearLayout.LayoutParams(btnSize, btnSize).apply {
            marginEnd = dp(22)
        }
        val endParams = LinearLayout.LayoutParams(btnSize, btnSize)

        controlsBar.addView(btnMute, muteParams)
        controlsBar.addView(btnVideo, videoParams)
        controlsBar.addView(btnEndCall, endParams)

        val controlsParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
        ).apply {
            bottomMargin = dp(20)
        }
        rootLayout.addView(controlsBar, controlsParams)

        setupPipTouchHandling()

        ViewCompat.setOnApplyWindowInsetsListener(rootLayout) { _, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars())
            safeTopInset = bars.top
            safeBottomInset = bars.bottom
            (tvDoctorName.layoutParams as FrameLayout.LayoutParams).topMargin = bars.top + dp(12)
            tvDoctorName.requestLayout()
            (controlsBar.layoutParams as FrameLayout.LayoutParams).bottomMargin = bars.bottom + dp(20)
            controlsBar.requestLayout()
            if (!isDraggingPip && rootLayout.width > 0 && rootLayout.height > 0) {
                rootLayout.post { snapPipToCorner(pipCorner, animate = false) }
            }
            insets
        }

        rootLayout.addOnLayoutChangeListener { _, _, _, _, _, _, _, _, _ ->
            if (!hasPositionedPip && rootLayout.width > 0 && rootLayout.height > 0 && pipContainer.width > 0) {
                hasPositionedPip = true
                snapPipToCorner(pipCorner, animate = false)
            }
        }

        setContentView(rootLayout)
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun setupPipTouchHandling() {
        val touchSlop = ViewConfiguration.get(this).scaledTouchSlop
        var downRawX = 0f
        var downRawY = 0f
        var offsetX = 0f
        var offsetY = 0f

        pipContainer.setOnClickListener { toggleFullSmallSwap() }

        pipContainer.setOnTouchListener { view, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    view.animate().cancel()
                    downRawX = event.rawX
                    downRawY = event.rawY
                    offsetX = view.x - event.rawX
                    offsetY = view.y - event.rawY
                    isDraggingPip = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = kotlin.math.abs(event.rawX - downRawX)
                    val dy = kotlin.math.abs(event.rawY - downRawY)
                    if (!isDraggingPip && (dx > touchSlop || dy > touchSlop)) {
                        isDraggingPip = true
                    }
                    if (isDraggingPip) {
                        val (minX, maxX, minY, maxY) = computePipBounds()
                        view.x = (event.rawX + offsetX).coerceIn(minX, maxX)
                        view.y = (event.rawY + offsetY).coerceIn(minY, maxY)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    val wasDragging = isDraggingPip
                    isDraggingPip = false
                    if (!wasDragging) {
                        view.performClick()
                    } else {
                        pipCorner = findNearestCorner(view.x, view.y)
                        snapPipToCorner(pipCorner, animate = true)
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    isDraggingPip = false
                    pipCorner = findNearestCorner(view.x, view.y)
                    snapPipToCorner(pipCorner, animate = true)
                    true
                }
                else -> false
            }
        }
    }

    private data class PipBounds(val minX: Float, val maxX: Float, val minY: Float, val maxY: Float)

    private fun computePipBounds(): PipBounds {
        val sideMargin = dp(12).toFloat()
        val minX = sideMargin
        val maxX = (rootLayout.width - pipContainer.width - sideMargin).coerceAtLeast(minX)
        val topRef = if (tvDoctorName.visibility == View.VISIBLE && tvDoctorName.bottom > 0) {
            tvDoctorName.bottom + dp(6)
        } else {
            safeTopInset + dp(16)
        }
        val minY = topRef.toFloat()
        val controlsTop = if (controlsBar.top > 0) {
            controlsBar.top - dp(12)
        } else {
            rootLayout.height - safeBottomInset - dp(96)
        }
        val maxY = (controlsTop - pipContainer.height).toFloat().coerceAtLeast(minY)
        return PipBounds(minX, maxX, minY, maxY)
    }

    private fun findNearestCorner(x: Float, y: Float): PipCorner {
        val bounds = computePipBounds()
        val centerX = x + pipContainer.width / 2f
        val centerY = y + pipContainer.height / 2f
        val midX = (bounds.minX + bounds.maxX + pipContainer.width) / 2f
        val midY = (bounds.minY + bounds.maxY + pipContainer.height) / 2f
        val isLeft = centerX < midX
        val isTop = centerY < midY
        return when {
            isTop && isLeft -> PipCorner.TOP_LEFT
            isTop -> PipCorner.TOP_RIGHT
            isLeft -> PipCorner.BOTTOM_LEFT
            else -> PipCorner.BOTTOM_RIGHT
        }
    }

    private fun snapPipToCorner(corner: PipCorner, animate: Boolean) {
        if (rootLayout.width <= 0 || pipContainer.width <= 0) return
        val b = computePipBounds()
        val targetX = when (corner) {
            PipCorner.TOP_LEFT, PipCorner.BOTTOM_LEFT -> b.minX
            PipCorner.TOP_RIGHT, PipCorner.BOTTOM_RIGHT -> b.maxX
        }
        val targetY = when (corner) {
            PipCorner.TOP_LEFT, PipCorner.TOP_RIGHT -> b.minY
            PipCorner.BOTTOM_LEFT, PipCorner.BOTTOM_RIGHT -> b.maxY
        }
        pipContainer.animate().cancel()
        if (animate) {
            pipContainer.animate()
                .x(targetX)
                .y(targetY)
                .setDuration(220L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        } else {
            pipContainer.x = targetX
            pipContainer.y = targetY
        }
    }

    private fun toggleFullSmallSwap() {
        val now = SystemClock.elapsedRealtime()
        if (now - lastSwapElapsedMs < 350L) return
        lastSwapElapsedMs = now
        isSwapped = !isSwapped
        syncVideoSlots(forceRebindAll = true)
    }

    /**
     * Binds tiles into fresh DefaultVideoRenderView instances only when a slot assignment
     * actually changes (or on swap). Never reuses an already-unbound DefaultVideoRenderView,
     * because Chime's unbindVideoView releases its EglRenderer.
     */
    private fun syncVideoSlots(forceRebindAll: Boolean) {
        val av = audioVideo
        val desiredFullTileId = if (isSwapped) localTileId else remoteTileId
        val desiredPipTileId = if (isSwapped) remoteTileId else localTileId

        val fullChanged = forceRebindAll || (fullBoundTileId != desiredFullTileId)
        val pipChanged = forceRebindAll || (pipBoundTileId != desiredPipTileId)

        if (fullChanged) {
            fullBoundTileId?.let { av?.unbindVideoView(it) }
            fullVideoSlot.removeAllViews()
            fullBoundTileId = null
        }
        if (pipChanged) {
            pipBoundTileId?.let { av?.unbindVideoView(it) }
            pipVideoSlot.removeAllViews()
            pipBoundTileId = null
        }

        if (fullChanged && av != null && desiredFullTileId != null) {
            val isLocal = (desiredFullTileId == localTileId)
            val view = DefaultVideoRenderView(this).apply {
                setZOrderMediaOverlay(false)
                mirror = isLocal
                scalingType = if (isLocal) VideoScalingType.AspectFill else VideoScalingType.AspectFit
            }
            fullVideoSlot.addView(
                view,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            )
            av.bindVideoView(view, desiredFullTileId)
            fullBoundTileId = desiredFullTileId
        }

        if (pipChanged && av != null && desiredPipTileId != null) {
            val isLocal = (desiredPipTileId == localTileId)
            val view = DefaultVideoRenderView(this).apply {
                setZOrderMediaOverlay(true)
                mirror = isLocal
                scalingType = VideoScalingType.AspectFill
            }
            pipVideoSlot.addView(
                view,
                FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT
                )
            )
            av.bindVideoView(view, desiredPipTileId)
            pipBoundTileId = desiredPipTileId
        }

        updateStatusOverlays()
    }

    private fun updateStatusOverlays() {
        val remoteStatusMsg = when {
            remoteTileId == null -> "Waiting..."
            isRemotePaused -> "Video paused"
            else -> null
        }

        if (isSwapped) {
            // Patient is Full Screen, Doctor is Small PiP
            tvWaitingDoctor.visibility = View.GONE
            tvFullStatusOverlay.text = "Video Off"
            tvFullStatusOverlay.visibility = if (!isVideoOn) View.VISIBLE else View.GONE

            if (remoteStatusMsg != null) {
                tvPipStatusOverlay.text = remoteStatusMsg
                tvPipStatusOverlay.visibility = View.VISIBLE
            } else {
                tvPipStatusOverlay.visibility = View.GONE
            }
        } else {
            // Doctor is Full Screen, Patient is Small PiP
            tvFullStatusOverlay.visibility = View.GONE
            if (remoteStatusMsg != null) {
                tvWaitingDoctor.text = remoteStatusMsg
                tvWaitingDoctor.visibility = View.VISIBLE
            } else {
                tvWaitingDoctor.visibility = View.GONE
            }

            tvPipStatusOverlay.text = "Video Off"
            tvPipStatusOverlay.visibility = if (!isVideoOn) View.VISIBLE else View.GONE
        }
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
                localTileId?.let { id ->
                    av.unbindVideoView(id)
                    if (fullBoundTileId == id) {
                        fullVideoSlot.removeAllViews()
                        fullBoundTileId = null
                    }
                    if (pipBoundTileId == id) {
                        pipVideoSlot.removeAllViews()
                        pipBoundTileId = null
                    }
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
            updateStatusOverlays()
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
                runOnUiThread {
                    if (tileState.isLocalTile) {
                        localTileId = tileState.tileId
                    } else {
                        remoteTileId = tileState.tileId
                        isRemotePaused = false
                    }
                    syncVideoSlots(forceRebindAll = false)
                }
            }

            override fun onVideoTileRemoved(tileState: VideoTileState) {
                runOnUiThread {
                    val id = tileState.tileId
                    audioVideo?.unbindVideoView(id)
                    if (fullBoundTileId == id) {
                        fullVideoSlot.removeAllViews()
                        fullBoundTileId = null
                    }
                    if (pipBoundTileId == id) {
                        pipVideoSlot.removeAllViews()
                        pipBoundTileId = null
                    }
                    if (tileState.isLocalTile) {
                        localTileId = null
                    } else {
                        remoteTileId = null
                        isRemotePaused = true
                    }
                    updateStatusOverlays()
                }
            }

            override fun onVideoTilePaused(tileState: VideoTileState) {
                if (!tileState.isLocalTile) {
                    runOnUiThread {
                        isRemotePaused = true
                        updateStatusOverlays()
                    }
                }
            }

            override fun onVideoTileResumed(tileState: VideoTileState) {
                if (!tileState.isLocalTile) {
                    runOnUiThread {
                        isRemotePaused = false
                        updateStatusOverlays()
                    }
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
            remoteTileId?.let { audioVideo?.unbindVideoView(it) }
            audioVideo?.stop()
        } catch (_: Exception) {}
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        audioManager?.apply {
            mode = AudioManager.MODE_NORMAL
            isSpeakerphoneOn = false
        }
    }
}
