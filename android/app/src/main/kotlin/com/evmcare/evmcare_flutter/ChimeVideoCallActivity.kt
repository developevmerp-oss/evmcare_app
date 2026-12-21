package com.evmcare.evmcare_flutter

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Outline
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewOutlineProvider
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
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.RemoteVideoSource
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoScalingType
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileObserver
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.VideoTileState
import com.amazonaws.services.chime.sdk.meetings.audiovideo.video.gl.TextureRenderView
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

/**
 * Exact Kotlin port of Android `VideoCallActivity.java` using AWS Chime SDK 0.25.3.
 */
class ChimeVideoCallActivity : AppCompatActivity() {

    companion object {
        private const val TAG = "ChimeActivity"
        private const val AUDIO_PERMISSION_CODE = 101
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
    private lateinit var remoteContainer: FrameLayout
    private lateinit var localContainer: FrameLayout
    private lateinit var remoteRenderView: TextureRenderView
    private lateinit var localRenderView: TextureRenderView
    private lateinit var tvRemoteStatusOverlay: TextView
    private lateinit var tvLocalStatusOverlay: TextView
    private lateinit var tvRemotePipName: TextView
    private lateinit var tvLocalPipName: TextView
    private lateinit var remoteBorderOverlay: View
    private lateinit var localBorderOverlay: View
    private lateinit var controlsBar: LinearLayout
    private lateinit var tvDoctorName: TextView
    private lateinit var btnMute: ImageButton
    private lateinit var btnVideo: ImageButton
    private lateinit var btnEndCall: ImageButton

    private var isMuted = false
    private var isVideoOn = true
    private var isSwapped = false
    private var isRemotePaused = false
    private var localTileId: Int? = null
    private var remoteTileId: Int? = null
    private var boundLocalTileId: Int? = null
    private var boundRemoteTileId: Int? = null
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
    private var doctorName: String = ""
    private var patientName: String = "You"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        token = intent.getStringExtra("TOKEN") ?: ""
        meetingId = intent.getStringExtra("MEETING_ID") ?: ""
        doctorName = (intent.getStringExtra("DOCTOR_NAME") ?: "").trim().ifEmpty { "Doctor" }
        patientName = (intent.getStringExtra("PATIENT_NAME") ?: "").trim().ifEmpty { "You" }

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

    private val pipOutlineProvider = object : ViewOutlineProvider() {
        override fun getOutline(view: View, outline: Outline) {
            outline.setRoundRect(0, 0, view.width, view.height, dp(10).toFloat())
        }
    }

    private fun createBorderOverlay(): View = View(this).apply {
        background = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(10).toFloat()
            setColor(Color.TRANSPARENT)
            setStroke(dp(2), Color.argb(220, 255, 255, 255))
        }
        visibility = View.GONE
    }

    private fun pipWidthPx(): Int {
        val screenW = resources.displayMetrics.widthPixels
        return (screenW * 0.28f).toInt().coerceIn(dp(96), dp(130))
    }

    private fun pipHeightPx(): Int {
        val screenH = resources.displayMetrics.heightPixels
        return (screenH * 0.20f).toInt().coerceIn(dp(136), dp(180))
    }

    private fun createPipNameLabel(): TextView = TextView(this).apply {
        setTextColor(Color.WHITE)
        setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
        typeface = Typeface.DEFAULT_BOLD
        gravity = Gravity.CENTER
        maxLines = 1
        ellipsize = android.text.TextUtils.TruncateAt.END
        setBackgroundColor(Color.argb(150, 0, 0, 0))
        setPadding(dp(6), dp(3), dp(6), dp(4))
        elevation = dp(2).toFloat()
        visibility = View.GONE
    }

    private fun activePipContainer(): FrameLayout =
        if (isSwapped) remoteContainer else localContainer

    @SuppressLint("ClickableViewAccessibility")
    private fun buildUi() {
        rootLayout = FrameLayout(this).apply {
            setBackgroundColor(Color.BLACK)
        }

        // 1. Permanent remote (Doctor) video container using TextureRenderView (no SurfaceView hole-punching)
        remoteContainer = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#18222D"))
        }
        remoteRenderView = TextureRenderView(this).apply {
            mirror = false
            scalingType = VideoScalingType.AspectFit
        }
        remoteContainer.addView(
            remoteRenderView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        tvRemoteStatusOverlay = TextView(this).apply {
            text = "Waiting..."
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#18222D"))
            setPadding(dp(16), dp(14), dp(16), dp(14))
            visibility = View.VISIBLE
        }
        remoteContainer.addView(
            tvRemoteStatusOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        remoteBorderOverlay = createBorderOverlay()
        remoteContainer.addView(
            remoteBorderOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        tvRemotePipName = createPipNameLabel()
        remoteContainer.addView(
            tvRemotePipName,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM
            )
        )
        rootLayout.addView(
            remoteContainer,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )

        // 2. Permanent local (Patient) video container using TextureRenderView
        localContainer = FrameLayout(this).apply {
            setBackgroundColor(Color.parseColor("#18222D"))
        }
        localRenderView = TextureRenderView(this).apply {
            mirror = true
            scalingType = VideoScalingType.AspectFill
        }
        localContainer.addView(
            localRenderView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        tvLocalStatusOverlay = TextView(this).apply {
            text = "Video Off"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
            typeface = Typeface.DEFAULT_BOLD
            gravity = Gravity.CENTER
            setBackgroundColor(Color.parseColor("#18222D"))
            setPadding(dp(8), dp(8), dp(8), dp(8))
            visibility = View.GONE
        }
        localContainer.addView(
            tvLocalStatusOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        localBorderOverlay = createBorderOverlay()
        localContainer.addView(
            localBorderOverlay,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT
            )
        )
        tvLocalPipName = createPipNameLabel()
        localContainer.addView(
            tvLocalPipName,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.BOTTOM
            )
        )
        rootLayout.addView(localContainer, FrameLayout.LayoutParams(pipWidthPx(), pipHeightPx()))

        // 3. Top participant name pill (always above PiP & status overlays)
        val nameBg = GradientDrawable().apply {
            shape = GradientDrawable.RECTANGLE
            cornerRadius = dp(14).toFloat()
            setColor(Color.argb(115, 0, 0, 0))
        }
        tvDoctorName = TextView(this).apply {
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            typeface = Typeface.DEFAULT_BOLD
            maxLines = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
            maxWidth = (resources.displayMetrics.widthPixels - pipWidthPx() - dp(36)).coerceAtLeast(dp(120))
            background = nameBg
            setPadding(dp(12), dp(6), dp(12), dp(6))
            elevation = dp(12).toFloat()
            setShadowLayer(2f, 1f, 1f, Color.BLACK)
        }
        val doctorParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.WRAP_CONTENT,
            FrameLayout.LayoutParams.WRAP_CONTENT,
            Gravity.TOP or Gravity.START
        ).apply {
            topMargin = dp(16)
            marginStart = dp(12)
            marginEnd = dp(12)
        }
        rootLayout.addView(tvDoctorName, doctorParams)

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
            elevation = dp(12).toFloat()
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

        applyLayoutMode(snapPip = false)

        ViewCompat.setOnApplyWindowInsetsListener(rootLayout) { _, insets ->
            val bars = insets.getInsets(
                WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.displayCutout()
            )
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
            val pip = activePipContainer()
            if (!hasPositionedPip && rootLayout.width > 0 && rootLayout.height > 0 && pip.width > 0) {
                hasPositionedPip = true
                snapPipToCorner(pipCorner, animate = false)
            }
        }

        setContentView(rootLayout)
        ViewCompat.requestApplyInsets(rootLayout)
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun attachPipTouchHandling(target: FrameLayout) {
        val touchSlop = ViewConfiguration.get(this).scaledTouchSlop
        var downRawX = 0f
        var downRawY = 0f
        var offsetX = 0f
        var offsetY = 0f

        target.isClickable = true
        target.setOnClickListener { toggleFullSmallSwap() }

        target.setOnTouchListener { view, event ->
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
        val pip = activePipContainer()
        val pipW = if (pip.width > 0) pip.width else dp(112)
        val pipH = if (pip.height > 0) pip.height else dp(160)
        val sideMargin = dp(12).toFloat()
        val minX = sideMargin
        val maxX = (rootLayout.width - pipW - sideMargin).coerceAtLeast(minX)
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
        val maxY = (controlsTop - pipH).toFloat().coerceAtLeast(minY)
        return PipBounds(minX, maxX, minY, maxY)
    }

    private fun findNearestCorner(x: Float, y: Float): PipCorner {
        val pip = activePipContainer()
        val pipW = if (pip.width > 0) pip.width else dp(112)
        val pipH = if (pip.height > 0) pip.height else dp(160)
        val bounds = computePipBounds()
        val centerX = x + pipW / 2f
        val centerY = y + pipH / 2f
        val midX = (bounds.minX + bounds.maxX + pipW) / 2f
        val midY = (bounds.minY + bounds.maxY + pipH) / 2f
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
        val pip = activePipContainer()
        if (rootLayout.width <= 0) return
        val b = computePipBounds()
        val targetX = when (corner) {
            PipCorner.TOP_LEFT, PipCorner.BOTTOM_LEFT -> b.minX
            PipCorner.TOP_RIGHT, PipCorner.BOTTOM_RIGHT -> b.maxX
        }
        val targetY = when (corner) {
            PipCorner.TOP_LEFT, PipCorner.TOP_RIGHT -> b.minY
            PipCorner.BOTTOM_LEFT, PipCorner.BOTTOM_RIGHT -> b.maxY
        }
        val nameParams = tvDoctorName.layoutParams as FrameLayout.LayoutParams
        val desiredGravity = if (corner == PipCorner.TOP_LEFT) {
            Gravity.TOP or Gravity.END
        } else {
            Gravity.TOP or Gravity.START
        }
        if (nameParams.gravity != desiredGravity) {
            nameParams.gravity = desiredGravity
            tvDoctorName.layoutParams = nameParams
        }
        pip.animate().cancel()
        if (animate) {
            pip.animate()
                .x(targetX)
                .y(targetY)
                .setDuration(220L)
                .setInterpolator(DecelerateInterpolator())
                .start()
        } else {
            pip.x = targetX
            pip.y = targetY
        }
    }

    private fun toggleFullSmallSwap() {
        val now = SystemClock.elapsedRealtime()
        if (now - lastSwapElapsedMs < 250L) return
        lastSwapElapsedMs = now
        isSwapped = !isSwapped
        applyLayoutMode(snapPip = true)
    }

    /**
     * WhatsApp/Instagram-style instant swap: never unbinds or detaches TextureRenderViews.
     * Only updates container size, position, rounded outline, Z-order, and scalingType.
     */
    @SuppressLint("ClickableViewAccessibility")
    private fun applyLayoutMode(snapPip: Boolean) {
        val fullContainer = if (isSwapped) localContainer else remoteContainer
        val pipContainer = if (isSwapped) remoteContainer else localContainer
        val fullBorder = if (isSwapped) localBorderOverlay else remoteBorderOverlay
        val pipBorder = if (isSwapped) remoteBorderOverlay else localBorderOverlay
        val fullRender = if (isSwapped) localRenderView else remoteRenderView
        val pipRender = if (isSwapped) remoteRenderView else localRenderView

        // Full-screen container
        fullContainer.animate().cancel()
        fullContainer.setOnTouchListener(null)
        fullContainer.setOnClickListener(null)
        fullContainer.isClickable = false
        fullContainer.setPadding(0, 0, 0, 0)
        fullContainer.elevation = 0f
        fullContainer.clipToOutline = false
        fullContainer.outlineProvider = ViewOutlineProvider.    BACKGROUND
        fullContainer.x = 0f
        fullContainer.y = 0f
        fullContainer.layoutParams = FrameLayout.LayoutParams(
            FrameLayout.LayoutParams.MATCH_PARENT,
            FrameLayout.LayoutParams.MATCH_PARENT
        )
        fullBorder.visibility = View.GONE
        fullRender.scalingType = if (fullContainer === localContainer) {
            VideoScalingType.AspectFill
        } else {
            VideoScalingType.AspectFit
        }

        val fullPipLabel = if (isSwapped) localBorderOverlay else remoteBorderOverlay
        val pipNameLabel = if (isSwapped) tvRemotePipName else tvLocalPipName
        val fullNameLabel = if (isSwapped) tvLocalPipName else tvRemotePipName
        fullPipLabel.visibility = View.GONE
        fullNameLabel.visibility = View.GONE

        // PiP container
        val pipInset = dp(2)
        pipContainer.animate().cancel()
        pipContainer.setPadding(pipInset, pipInset, pipInset, pipInset)
        pipContainer.elevation = dp(8).toFloat()
        pipContainer.outlineProvider = pipOutlineProvider
        pipContainer.clipToOutline = true
        pipContainer.layoutParams = FrameLayout.LayoutParams(pipWidthPx(), pipHeightPx())
        pipBorder.visibility = View.VISIBLE
        pipRender.scalingType = VideoScalingType.AspectFill
        attachPipTouchHandling(pipContainer)

        // Update dynamic names for both full-screen top label and PiP badge
        updateParticipantLabels()
        pipNameLabel.bringToFront()
        pipBorder.bringToFront()

        // Keep Z-order: full-screen at bottom, then PiP, then doctor name & controls
        pipContainer.bringToFront()
        tvDoctorName.bringToFront()
        controlsBar.bringToFront()

        updateStatusOverlays()

        if (snapPip && rootLayout.width > 0 && rootLayout.height > 0) {
            pipContainer.post { snapPipToCorner(pipCorner, animate = false) }
        }
    }

    private fun updateStatusOverlays() {
        val remoteStatusMsg = when {
            remoteTileId == null -> "Waiting..."
            isRemotePaused -> "Video paused"
            else -> null
        }

        if (remoteStatusMsg != null) {
            tvRemoteStatusOverlay.text = remoteStatusMsg
            tvRemoteStatusOverlay.setTextSize(
                TypedValue.COMPLEX_UNIT_SP,
                if (isSwapped) 12f else 15f
            )
            tvRemoteStatusOverlay.visibility = View.VISIBLE
            remoteRenderView.visibility = View.INVISIBLE
        } else {
            tvRemoteStatusOverlay.visibility = View.GONE
            remoteRenderView.visibility = View.VISIBLE
        }

        if (!isVideoOn) {
            tvLocalStatusOverlay.text = "Video Off"
            tvLocalStatusOverlay.setTextSize(
                TypedValue.COMPLEX_UNIT_SP,
                if (isSwapped) 15f else 12f
            )
            tvLocalStatusOverlay.visibility = View.VISIBLE
            localRenderView.visibility = View.INVISIBLE
        } else {
            tvLocalStatusOverlay.visibility = View.GONE
            localRenderView.visibility = View.VISIBLE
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

    private fun updateParticipantLabels() {
        val activeFullName = if (isSwapped) patientName else doctorName
        val activePipName = if (isSwapped) doctorName else patientName

        if (activeFullName.isNotEmpty()) {
            tvDoctorName.text = activeFullName
            tvDoctorName.visibility = View.VISIBLE
        } else {
            tvDoctorName.visibility = View.GONE
        }

        if (isSwapped) {
            tvLocalPipName.visibility = View.GONE
            if (activePipName.isNotEmpty()) {
                tvRemotePipName.text = activePipName
                tvRemotePipName.visibility = View.VISIBLE
            } else {
                tvRemotePipName.visibility = View.GONE
            }
        } else {
            tvRemotePipName.visibility = View.GONE
            if (activePipName.isNotEmpty()) {
                tvLocalPipName.text = activePipName
                tvLocalPipName.visibility = View.VISIBLE
            } else {
                tvLocalPipName.visibility = View.GONE
            }
        }
    }

    private fun setupControls() {
        updateParticipantLabels()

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
                boundLocalTileId?.let { id ->
                    av.unbindVideoView(id)
                }
                boundLocalTileId = null
                localTileId = null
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
                leaveCallAndFinish()
            }
            .setNegativeButton("Cancel") { dialog, _ ->
                dialog.dismiss()
            }
            .show()
    }

    /**
     * Leaves the local Chime session without calling `video/end/patient`.
     * Calling `video/end/patient` terminates the session on the server and blocks
     * the patient from rejoining an ongoing consultation.
     */
    private fun leaveCallAndFinish() {
        Log.i(TAG, "Leaving Chime call locally (meetingId=$meetingId) without ending server session")
        try {
            meetingSession?.audioVideo?.stop()
        } catch (e: Exception) {
            Log.e(TAG, "Error stopping audioVideo on leave: ${e.message}")
        }
        finish()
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
                runOnUiThread {
                    if (isVideoOn) {
                        audioVideo?.startLocalVideo()
                    }
                    audioVideo?.startRemoteVideo()
                    val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                    audioManager?.apply {
                        mode = AudioManager.MODE_IN_COMMUNICATION
                        isSpeakerphoneOn = true
                    }
                }
            }
        })
    }

    private fun addVideoTileObserver() {
        audioVideo?.addVideoTileObserver(object : VideoTileObserver {
            override fun onVideoTileAdded(tileState: VideoTileState) {
                runOnUiThread {
                    val av = audioVideo ?: return@runOnUiThread
                    val id = tileState.tileId
                    if (tileState.isLocalTile) {
                        localTileId = id
                        if (boundLocalTileId != id) {
                            boundLocalTileId?.let { av.unbindVideoView(it) }
                            av.bindVideoView(localRenderView, id)
                            boundLocalTileId = id
                        }
                    } else {
                        remoteTileId = id
                        isRemotePaused = tileState.pauseState.name != "Unpaused"
                        if (boundRemoteTileId != id) {
                            boundRemoteTileId?.let { av.unbindVideoView(it) }
                            av.bindVideoView(remoteRenderView, id)
                            boundRemoteTileId = id
                        }
                    }
                    updateStatusOverlays()
                }
            }

            override fun onVideoTileRemoved(tileState: VideoTileState) {
                runOnUiThread {
                    val id = tileState.tileId
                    audioVideo?.unbindVideoView(id)
                    if (tileState.isLocalTile) {
                        if (boundLocalTileId == id) boundLocalTileId = null
                        if (localTileId == id) localTileId = null
                    } else {
                        if (boundRemoteTileId == id) boundRemoteTileId = null
                        if (remoteTileId == id) remoteTileId = null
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
            boundLocalTileId?.let { audioVideo?.unbindVideoView(it) }
            boundRemoteTileId?.let { audioVideo?.unbindVideoView(it) }
            audioVideo?.stop()
        } catch (_: Exception) {}
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        audioManager?.apply {
            mode = AudioManager.MODE_NORMAL
            isSpeakerphoneOn = false
        }
    }
}
