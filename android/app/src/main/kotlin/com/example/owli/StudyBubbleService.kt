package com.example.owli

import android.animation.ValueAnimator
import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.Outline
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Process
import android.provider.Settings
import android.text.TextUtils
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewOutlineProvider
import android.view.WindowManager
import android.view.animation.DecelerateInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import org.json.JSONArray
import org.json.JSONObject
import kotlin.math.abs
import kotlin.math.min

class StudyBubbleService : Service() {

    private data class CachedFlashcard(
        val deckId: String,
        val deckTitle: String,
        val cardId: String,
        val front: String,
        val back: String,
    )

    private lateinit var windowManager: WindowManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var bubbleView: View? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var quizOverlayView: View? = null

    private var dueCards: MutableList<CachedFlashcard> = mutableListOf()
    private var currentCardIndex: Int = 0
    private var isCardFlipped: Boolean = false
    private var activeNudgeBanner: String? = null

    private var shieldEnabled: Boolean = false
    private var watchedPackages: Set<String> = emptySet()
    private var thresholdMinutes: Int = 15

    private val shieldPollRunnable = object : Runnable {
        override fun run() {
            checkDoomscrollShield()
            mainHandler.postDelayed(this, SHIELD_POLL_INTERVAL_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        isRunning = true
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START
        if (action == ACTION_STOP) {
            stopSelf()
            return START_NOT_STICKY
        }

        if (!Settings.canDrawOverlays(this)) {
            stopSelf()
            return START_NOT_STICKY
        }

        startForegroundNotification()
        reloadStateFromPrefs()
        ensureBubbleVisible()
        restartShieldPoller()

        when (action) {
            ACTION_REFRESH_DATA -> {
                if (quizOverlayView != null) {
                    renderQuizOverlay()
                }
            }
            ACTION_TRIGGER_TEST_NUDGE -> {
                activeNudgeBanner = DEFAULT_NUDGE_MESSAGE
                isCardFlipped = false
                showQuizOverlay()
            }
        }

        return START_STICKY
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(shieldPollRunnable)
        removeQuizOverlay()
        removeBubbleView()
        isRunning = false
        super.onDestroy()
    }

    private fun startForegroundNotification() {
        createNotificationChannel()
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val stopIntent = Intent(this, StudyBubbleService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPendingIntent = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, NOTIFICATION_CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val notification = builder
            .setContentTitle("Owli Study Bubble active")
            .setContentText("Tap the floating Owli bubble for quick flashcards.")
            .setSmallIcon(R.mipmap.ic_launcher)
            .setOngoing(true)
            .setContentIntent(openPendingIntent)
            .addAction(
                Notification.Action.Builder(
                    null,
                    "Stop",
                    stopPendingIntent,
                ).build(),
            )
            .build()

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channel = NotificationChannel(
            NOTIFICATION_CHANNEL_ID,
            "Owli Study Bubble",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description = "Keeps the floating Owli flashcard bubble active."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun reloadStateFromPrefs() {
        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        shieldEnabled = prefs.getBoolean(KEY_SHIELD_ENABLED, false)
        watchedPackages = prefs.getStringSet(KEY_SHIELD_PACKAGES, emptySet())?.toSet() ?: emptySet()
        thresholdMinutes = prefs.getInt(KEY_SHIELD_THRESHOLD_MINUTES, 15).coerceIn(1, 180)

        val rawJson = prefs.getString(KEY_DUE_CARDS_JSON, null)
        val parsed = mutableListOf<CachedFlashcard>()
        if (!rawJson.isNullOrBlank()) {
            try {
                val array = JSONArray(rawJson)
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val deckId = obj.optString("deckId").trim()
                    val cardId = obj.optString("cardId").trim()
                    val front = obj.optString("front").trim()
                    val back = obj.optString("back").trim()
                    val deckTitle = obj.optString("deckTitle").trim().ifEmpty { "Study Deck" }
                    if (deckId.isNotEmpty() && cardId.isNotEmpty() && front.isNotEmpty()) {
                        parsed.add(
                            CachedFlashcard(
                                deckId = deckId,
                                deckTitle = deckTitle,
                                cardId = cardId,
                                front = front,
                                back = back,
                            ),
                        )
                    }
                }
            } catch (_: Exception) {
                // Keep empty list if malformed.
            }
        }
        dueCards = parsed
        if (currentCardIndex >= dueCards.size) {
            currentCardIndex = 0
        }
    }

    private fun restartShieldPoller() {
        mainHandler.removeCallbacks(shieldPollRunnable)
        if (shieldEnabled && watchedPackages.isNotEmpty()) {
            mainHandler.postDelayed(shieldPollRunnable, SHIELD_POLL_INTERVAL_MS)
        }
    }

    private fun ensureBubbleVisible() {
        if (bubbleView != null) return

        val bubbleSizePx = dp(60)
        val metrics = resources.displayMetrics
        val marginPx = dp(12)

        val params = WindowManager.LayoutParams(
            bubbleSizePx,
            bubbleSizePx,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            x = metrics.widthPixels - bubbleSizePx - marginPx
            y = (metrics.heightPixels * 0.28f).toInt()
        }

        val container = FrameLayout(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#4A269B"))
                setStroke(dp(3), Color.parseColor("#F5B041"))
            }
            elevation = dp(8).toFloat()
            val pad = dp(8)
            setPadding(pad, pad, pad, pad)
        }

        val iconView = ImageView(this).apply {
            setImageResource(R.mipmap.ic_launcher)
            scaleType = ImageView.ScaleType.CENTER_CROP
            clipToOutline = true
            outlineProvider = object : ViewOutlineProvider() {
                override fun getOutline(view: View, outline: Outline) {
                    outline.setOval(0, 0, view.width, view.height)
                }
            }
        }
        container.addView(
            iconView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )

        val touchSlop = ViewConfiguration.get(this).scaledTouchSlop
        var initialX = 0
        var initialY = 0
        var initialTouchX = 0f
        var initialTouchY = 0f
        var isDragging = false

        container.setOnTouchListener { _, event ->
            val currentParams = bubbleParams ?: return@setOnTouchListener false
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initialX = currentParams.x
                    initialY = currentParams.y
                    initialTouchX = event.rawX
                    initialTouchY = event.rawY
                    isDragging = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - initialTouchX).toInt()
                    val dy = (event.rawY - initialTouchY).toInt()
                    if (!isDragging && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                        isDragging = true
                    }
                    if (isDragging) {
                        val screenW = resources.displayMetrics.widthPixels
                        val screenH = resources.displayMetrics.heightPixels
                        currentParams.x = (initialX + dx).coerceIn(0, screenW - bubbleSizePx)
                        currentParams.y = (initialY + dy).coerceIn(dp(24), screenH - bubbleSizePx - dp(48))
                        try {
                            windowManager.updateViewLayout(container, currentParams)
                        } catch (_: Exception) {
                        }
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!isDragging) {
                        activeNudgeBanner = null
                        toggleQuizOverlay()
                    } else {
                        snapBubbleToEdge(container, currentParams, bubbleSizePx)
                    }
                    true
                }
                else -> false
            }
        }

        bubbleView = container
        bubbleParams = params
        try {
            windowManager.addView(container, params)
        } catch (_: Exception) {
            bubbleView = null
            bubbleParams = null
        }
    }

    private fun snapBubbleToEdge(
        view: View,
        params: WindowManager.LayoutParams,
        bubbleSizePx: Int,
    ) {
        val screenW = resources.displayMetrics.widthPixels
        val marginPx = dp(12)
        val centerX = params.x + (bubbleSizePx / 2)
        val targetX = if (centerX < screenW / 2) {
            marginPx
        } else {
            screenW - bubbleSizePx - marginPx
        }

        val animator = ValueAnimator.ofInt(params.x, targetX).apply {
            duration = 220L
            interpolator = DecelerateInterpolator()
            addUpdateListener { anim ->
                params.x = anim.animatedValue as Int
                try {
                    if (bubbleView != null) {
                        windowManager.updateViewLayout(view, params)
                    }
                } catch (_: Exception) {
                }
            }
        }
        animator.start()
    }

    private fun toggleQuizOverlay() {
        if (quizOverlayView != null) {
            removeQuizOverlay()
        } else {
            reloadStateFromPrefs()
            isCardFlipped = false
            showQuizOverlay()
        }
    }

    private fun showQuizOverlay() {
        if (quizOverlayView != null) {
            renderQuizOverlay()
            return
        }

        val screenW = resources.displayMetrics.widthPixels
        val cardWidth = min(screenW - dp(36), dp(340))

        val params = WindowManager.LayoutParams(
            cardWidth,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_DIM_BEHIND,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.CENTER
            dimAmount = 0.45f
        }

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable(
                GradientDrawable.Orientation.TOP_BOTTOM,
                intArrayOf(
                    Color.parseColor("#3B2378"),
                    Color.parseColor("#2B1760"),
                ),
            ).apply {
                cornerRadius = dp(24).toFloat()
                setStroke(dp(2), Color.parseColor("#9F5FF3"))
            }
            val pad = dp(18)
            setPadding(pad, pad, pad, pad)
            elevation = dp(12).toFloat()
        }

        quizOverlayView = root
        renderQuizOverlay()

        try {
            windowManager.addView(root, params)
        } catch (_: Exception) {
            quizOverlayView = null
        }
    }

    private fun renderQuizOverlay() {
        val root = quizOverlayView as? LinearLayout ?: return
        root.removeAllViews()

        // Optional Doomscroll Shield gentle nudge banner
        val nudge = activeNudgeBanner
        if (!nudge.isNullOrBlank()) {
            val banner = TextView(this).apply {
                text = nudge
                setTextColor(Color.parseColor("#6E4508"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                setTypeface(null, Typeface.BOLD)
                background = GradientDrawable().apply {
                    cornerRadius = dp(14).toFloat()
                    setColor(Color.parseColor("#FEF3D6"))
                }
                setPadding(dp(12), dp(8), dp(12), dp(8))
            }
            val bannerLp = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply {
                bottomMargin = dp(12)
            }
            root.addView(banner, bannerLp)
        }

        val currentCard = dueCards.getOrNull(currentCardIndex)

        // Header row: Deck title + close button
        val headerRow = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
        }

        val deckTitleView = TextView(this).apply {
            text = currentCard?.deckTitle ?: "Owli Study Bubble"
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            setTypeface(null, Typeface.BOLD)
            maxLines = 1
            ellipsize = TextUtils.TruncateAt.END
        }
        headerRow.addView(
            deckTitleView,
            LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f),
        )

        if (dueCards.isNotEmpty()) {
            val counterView = TextView(this).apply {
                text = "${currentCardIndex + 1} / ${dueCards.size}"
                setTextColor(Color.parseColor("#E2D4FF"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setTypeface(null, Typeface.BOLD)
                setPadding(dp(8), 0, dp(8), 0)
            }
            headerRow.addView(counterView)
        }

        val closeBtn = TextView(this).apply {
            text = "✕"
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 14f)
            setTypeface(null, Typeface.BOLD)
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#5B32B4"))
            }
            setOnClickListener {
                activeNudgeBanner = null
                removeQuizOverlay()
            }
        }
        headerRow.addView(closeBtn, LinearLayout.LayoutParams(dp(30), dp(30)))
        root.addView(
            headerRow,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(12) },
        )

        // Flashcard white face container
        val cardSurface = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                cornerRadius = dp(18).toFloat()
                setColor(Color.WHITE)
            }
            setPadding(dp(16), dp(14), dp(16), dp(16))
        }

        if (currentCard == null) {
            val emptyTitle = TextView(this).apply {
                text = "All caught up!"
                setTextColor(Color.parseColor("#241152"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 16f)
                setTypeface(null, Typeface.BOLD)
            }
            val emptyBody = TextView(this).apply {
                text = "Open Owli to sync more flashcards for quick floating reviews."
                setTextColor(Color.parseColor("#4E3D75"))
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
                setPadding(0, dp(6), 0, 0)
            }
            cardSurface.addView(emptyTitle)
            cardSurface.addView(emptyBody)
            root.addView(
                cardSurface,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { bottomMargin = dp(12) },
            )

            val doneBtn = makePillButton(
                label = "Close",
                bgColor = Color.parseColor("#7C2AE8"),
                textColor = Color.WHITE,
            ) {
                activeNudgeBanner = null
                removeQuizOverlay()
            }
            root.addView(
                doneBtn,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    dp(44),
                ),
            )
            return
        }

        val sideLabel = TextView(this).apply {
            text = if (isCardFlipped) "BACK · ANSWER" else "FRONT · QUESTION"
            setTextColor(Color.parseColor("#7C2AE8"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            setTypeface(null, Typeface.BOLD)
            letterSpacing = 0.08f
        }
        cardSurface.addView(sideLabel)

        val scrollContainer = ScrollView(this).apply {
            isFillViewport = false
        }
        val cardText = TextView(this).apply {
            text = if (isCardFlipped) currentCard.back else currentCard.front
            setTextColor(Color.parseColor("#241152"))
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15.5f)
            setTypeface(null, if (isCardFlipped) Typeface.NORMAL else Typeface.BOLD)
            setPadding(0, dp(8), 0, dp(4))
        }
        scrollContainer.addView(cardText)
        cardSurface.addView(
            scrollContainer,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ),
        )

        root.addView(
            cardSurface,
            LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { bottomMargin = dp(14) },
        )

        if (!isCardFlipped) {
            val flipBtn = makePillButton(
                label = "Flip Card",
                bgColor = Color.parseColor("#7C2AE8"),
                textColor = Color.WHITE,
            ) {
                isCardFlipped = true
                renderQuizOverlay()
            }
            root.addView(
                flipBtn,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    dp(44),
                ),
            )
        } else {
            val actionsRow = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
            }
            val stillLearningBtn = makePillButton(
                label = "Still Learning",
                bgColor = Color.parseColor("#FEF3D6"),
                textColor = Color.parseColor("#6E4508"),
            ) {
                recordCardRating(currentCard, "stillLearning")
            }
            val gotItBtn = makePillButton(
                label = "Got It",
                bgColor = Color.parseColor("#10B981"),
                textColor = Color.WHITE,
            ) {
                recordCardRating(currentCard, "gotIt")
            }

            actionsRow.addView(
                stillLearningBtn,
                LinearLayout.LayoutParams(0, dp(44), 1f).apply { marginEnd = dp(8) },
            )
            actionsRow.addView(
                gotItBtn,
                LinearLayout.LayoutParams(0, dp(44), 1f),
            )
            root.addView(
                actionsRow,
                LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ),
            )
        }
    }

    private fun makePillButton(
        label: String,
        bgColor: Int,
        textColor: Int,
        onClick: () -> Unit,
    ): TextView {
        return TextView(this).apply {
            text = label
            gravity = Gravity.CENTER
            setTextColor(textColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13.5f)
            setTypeface(null, Typeface.BOLD)
            background = GradientDrawable().apply {
                cornerRadius = dp(999).toFloat()
                setColor(bgColor)
            }
            setOnClickListener { onClick() }
        }
    }

    private fun recordCardRating(card: CachedFlashcard, result: String) {
        appendPendingRating(this, card.deckId, card.cardId, result)
        ratingListener?.invoke(card.deckId, card.cardId, result)

        if (currentCardIndex < dueCards.size) {
            dueCards.removeAt(currentCardIndex)
            if (currentCardIndex >= dueCards.size) {
                currentCardIndex = 0
            }
        }
        persistCurrentCards()
        isCardFlipped = false
        renderQuizOverlay()
    }

    private fun persistCurrentCards() {
        val array = JSONArray()
        for (card in dueCards) {
            val obj = JSONObject()
                .put("deckId", card.deckId)
                .put("deckTitle", card.deckTitle)
                .put("cardId", card.cardId)
                .put("front", card.front)
                .put("back", card.back)
            array.put(obj)
        }
        saveDueCardsJson(this, array.toString())
    }

    private fun checkDoomscrollShield() {
        if (!shieldEnabled || watchedPackages.isEmpty()) return
        if (quizOverlayView != null) return
        if (dueCards.isEmpty()) return
        if (!hasUsageAccessPermission(this)) return

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val now = System.currentTimeMillis()
        val lastNudgeMs = prefs.getLong(KEY_LAST_NUDGE_MS, 0L)
        if (now - lastNudgeMs < SHIELD_COOLDOWN_MS) return

        val usageStatsManager =
            getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return

        val foregroundPackage = detectCurrentForegroundPackage(usageStatsManager, now)
            ?: return
        if (foregroundPackage !in watchedPackages) return

        val thresholdMs = thresholdMinutes * 60_000L
        val windowStart = now - maxOf(thresholdMs * 2L, 60L * 60_000L)
        val stats = usageStatsManager.queryUsageStats(
            UsageStatsManager.INTERVAL_DAILY,
            windowStart,
            now,
        ) ?: return

        val totalForegroundMs = stats
            .filter { it.packageName == foregroundPackage }
            .sumOf { it.totalTimeInForeground }

        if (totalForegroundMs >= thresholdMs) {
            prefs.edit().putLong(KEY_LAST_NUDGE_MS, now).apply()
            activeNudgeBanner = DEFAULT_NUDGE_MESSAGE
            isCardFlipped = false
            showQuizOverlay()
        }
    }

    private fun detectCurrentForegroundPackage(
        usageStatsManager: UsageStatsManager,
        nowMs: Long,
    ): String? {
        val events = usageStatsManager.queryEvents(nowMs - 2L * 60_000L, nowMs)
        val event = UsageEvents.Event()
        var latestPackage: String? = null
        while (events.hasNextEvent()) {
            events.getNextEvent(event)
            val isResumed = event.eventType == UsageEvents.Event.ACTIVITY_RESUMED ||
                @Suppress("DEPRECATION")
                (event.eventType == UsageEvents.Event.MOVE_TO_FOREGROUND)
            if (isResumed && !event.packageName.isNullOrBlank()) {
                latestPackage = event.packageName
            }
        }
        return latestPackage
    }

    private fun removeBubbleView() {
        val view = bubbleView ?: return
        bubbleView = null
        bubbleParams = null
        try {
            windowManager.removeView(view)
        } catch (_: Exception) {
        }
    }

    private fun removeQuizOverlay() {
        val view = quizOverlayView ?: return
        quizOverlayView = null
        try {
            windowManager.removeView(view)
        } catch (_: Exception) {
        }
    }

    private fun overlayWindowType(): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
    }

    private fun dp(value: Int): Int {
        return (value * resources.displayMetrics.density).toInt()
    }

    companion object {
        const val ACTION_START = "com.example.owli.action.START_STUDY_BUBBLE"
        const val ACTION_STOP = "com.example.owli.action.STOP_STUDY_BUBBLE"
        const val ACTION_REFRESH_DATA = "com.example.owli.action.REFRESH_STUDY_BUBBLE"
        const val ACTION_TRIGGER_TEST_NUDGE = "com.example.owli.action.TRIGGER_TEST_NUDGE"

        private const val NOTIFICATION_CHANNEL_ID = "owli_study_bubble_channel"
        private const val NOTIFICATION_ID = 4208
        private const val SHIELD_POLL_INTERVAL_MS = 30_000L
        private const val SHIELD_COOLDOWN_MS = 15L * 60_000L
        private const val DEFAULT_NUDGE_MESSAGE =
            "You've been scrolling — knock out 3 quick cards?"

        private const val PREFS_NAME = "owli_study_bubble_prefs"
        private const val KEY_DUE_CARDS_JSON = "due_cards_json"
        private const val KEY_PENDING_RATINGS_JSON = "pending_ratings_json"
        private const val KEY_SHIELD_ENABLED = "shield_enabled"
        private const val KEY_SHIELD_PACKAGES = "shield_packages"
        private const val KEY_SHIELD_THRESHOLD_MINUTES = "shield_threshold_minutes"
        private const val KEY_LAST_NUDGE_MS = "last_nudge_ms"

        @Volatile
        var isRunning: Boolean = false

        @Volatile
        var ratingListener: ((deckId: String, cardId: String, result: String) -> Unit)? = null

        fun hasUsageAccessPermission(context: Context): Boolean {
            val appOps = context.getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager
                ?: return false
            val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                appOps.unsafeCheckOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName,
                )
            } else {
                @Suppress("DEPRECATION")
                appOps.checkOpNoThrow(
                    AppOpsManager.OPSTR_GET_USAGE_STATS,
                    Process.myUid(),
                    context.packageName,
                )
            }
            return mode == AppOpsManager.MODE_ALLOWED
        }

        fun saveDueCardsJson(context: Context, cardsJson: String) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_DUE_CARDS_JSON, cardsJson)
                .apply()
        }

        fun saveShieldConfig(
            context: Context,
            enabled: Boolean,
            watchedPackages: List<String>,
            thresholdMinutes: Int,
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_SHIELD_ENABLED, enabled)
                .putStringSet(KEY_SHIELD_PACKAGES, watchedPackages.toSet())
                .putInt(KEY_SHIELD_THRESHOLD_MINUTES, thresholdMinutes.coerceIn(1, 180))
                .apply()
        }

        @Synchronized
        fun appendPendingRating(
            context: Context,
            deckId: String,
            cardId: String,
            result: String,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existing = prefs.getString(KEY_PENDING_RATINGS_JSON, "[]") ?: "[]"
            val array = try {
                JSONArray(existing)
            } catch (_: Exception) {
                JSONArray()
            }
            array.put(
                JSONObject()
                    .put("deckId", deckId)
                    .put("cardId", cardId)
                    .put("result", result)
                    .put("ratedAtMs", System.currentTimeMillis()),
            )
            prefs.edit().putString(KEY_PENDING_RATINGS_JSON, array.toString()).apply()
        }

        @Synchronized
        fun consumePendingRatingsJson(context: Context): String {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existing = prefs.getString(KEY_PENDING_RATINGS_JSON, "[]") ?: "[]"
            prefs.edit().putString(KEY_PENDING_RATINGS_JSON, "[]").apply()
            return existing
        }
    }
}
