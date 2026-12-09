package com.example.owli

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Color
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import java.util.Locale

/**
 * Pure native Android Live Pomodoro notification manager.
 *
 * Renders a custom Cosmic Purple ongoing, silent, lock-screen visible countdown
 * notification via [Notification.DecoratedCustomViewStyle] with a live native
 * countdown Chronometer (zero per-second battery spam) whenever a Pomodoro
 * session is active — even when the Floating Study Bubble is off.
 */
object PomodoroNotificationManager {
    private const val LEGACY_CHANNEL_ID = "owli_pomodoro_live"
    const val CHANNEL_ID = "owli_pomodoro_live_v2"
    private const val CHANNEL_NAME = "Live Pomodoro Timer"
    private const val CHANNEL_DESCRIPTION =
        "Live countdown timer and quick controls for active Owli Pomodoro sessions."
    private const val NOTIFICATION_ID = 4209

    private const val COSMIC_PURPLE_COLOR = 0xFF7C2AE8.toInt()
    private const val FOCUS_BADGE_TEXT_COLOR = 0xFF6E4508.toInt()
    private const val BREAK_BADGE_TEXT_COLOR = 0xFF0E7490.toInt()

    private const val REQUEST_OPEN_APP = 4210
    private const val REQUEST_PAUSE = 4211
    private const val REQUEST_RESUME = 4212
    private const val REQUEST_RESET = 4213

    fun updateFromState(
        context: Context,
        isActive: Boolean,
        isRunning: Boolean,
        isBreak: Boolean,
        remainingSeconds: Int,
        totalSeconds: Int,
        endTimeMs: Long?,
    ) {
        if (!isActive) {
            cancel(context)
            return
        }

        val now = System.currentTimeMillis()
        val effectiveRemaining = if (isRunning && endTimeMs != null && endTimeMs > 0L) {
            val diffMs = endTimeMs - now
            if (diffMs <= 0L) 0 else ((diffMs + 999L) / 1000L).toInt()
        } else {
            remainingSeconds.coerceAtLeast(0)
        }

        if (isRunning && effectiveRemaining <= 0) {
            cancel(context)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        ensureChannel(manager)

        val safeTotal = totalSeconds.coerceAtLeast(1)
        val clampedRemaining = effectiveRemaining.coerceIn(0, safeTotal)
        val elapsedProgress = (safeTotal - clampedRemaining).coerceIn(0, safeTotal)
        val targetEndMs = endTimeMs?.takeIf { it > 0L }
            ?: (now + clampedRemaining * 1000L)
        val remainingMs = (targetEndMs - now).coerceAtLeast(0L)
        val chronometerBase = SystemClock.elapsedRealtime() + remainingMs

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_OPEN_APP,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val primaryActionPendingIntent = if (isRunning) {
            buildReceiverPendingIntent(
                context = context,
                action = PomodoroNotificationReceiver.ACTION_PAUSE,
                requestCode = REQUEST_PAUSE,
            )
        } else {
            buildReceiverPendingIntent(
                context = context,
                action = PomodoroNotificationReceiver.ACTION_RESUME,
                requestCode = REQUEST_RESUME,
            )
        }

        val resetPendingIntent = buildReceiverPendingIntent(
            context = context,
            action = PomodoroNotificationReceiver.ACTION_RESET,
            requestCode = REQUEST_RESET,
        )

        val title = if (isBreak) "Owli Break Time" else "Owli Focus Session"
        val phaseLabel = if (isBreak) "BREAK" else "FOCUS"
        val phaseBgRes = if (isBreak) {
            R.drawable.notification_phase_break_bg
        } else {
            R.drawable.notification_phase_focus_bg
        }
        val phaseTextColor = if (isBreak) BREAK_BADGE_TEXT_COLOR else FOCUS_BADGE_TEXT_COLOR
        val pausedLabel = "Paused • ${formatTime(clampedRemaining)}"

        val collapsedViews = buildCollapsedViews(
            context = context,
            isRunning = isRunning,
            phaseLabel = phaseLabel,
            phaseBgRes = phaseBgRes,
            phaseTextColor = phaseTextColor,
            chronometerBase = chronometerBase,
            pausedLabel = pausedLabel,
            primaryActionPendingIntent = primaryActionPendingIntent,
        )

        val expandedViews = buildExpandedViews(
            context = context,
            isRunning = isRunning,
            isBreak = isBreak,
            title = title,
            phaseLabel = phaseLabel,
            phaseBgRes = phaseBgRes,
            phaseTextColor = phaseTextColor,
            chronometerBase = chronometerBase,
            pausedLabel = pausedLabel,
            safeTotal = safeTotal,
            elapsedProgress = elapsedProgress,
            primaryActionPendingIntent = primaryActionPendingIntent,
            resetPendingIntent = resetPendingIntent,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setColor(COSMIC_PURPLE_COLOR)
            .setContentTitle(title)
            .setContentText(
                if (isRunning) {
                    if (isBreak) "Break in progress" else "Focus session in progress"
                } else {
                    pausedLabel
                },
            )
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(openPendingIntent)
            .setShowWhen(false)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            builder
                .setStyle(Notification.DecoratedCustomViewStyle())
                .setCustomContentView(collapsedViews)
                .setCustomBigContentView(expandedViews)
        } else {
            @Suppress("DEPRECATION")
            builder.setContent(collapsedViews)
        }

        try {
            manager.notify(NOTIFICATION_ID, builder.build())
        } catch (_: SecurityException) {
            // Notification permission revoked between check and notify.
        }
    }

    fun cancel(context: Context) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
            ?: return
        manager.cancel(NOTIFICATION_ID)
    }

    private fun buildCollapsedViews(
        context: Context,
        isRunning: Boolean,
        phaseLabel: String,
        phaseBgRes: Int,
        phaseTextColor: Int,
        chronometerBase: Long,
        pausedLabel: String,
        primaryActionPendingIntent: PendingIntent,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_pomodoro_collapsed)
        views.setTextViewText(R.id.notif_collapsed_phase, phaseLabel)
        views.setTextColor(R.id.notif_collapsed_phase, phaseTextColor)
        views.setInt(R.id.notif_collapsed_phase, "setBackgroundResource", phaseBgRes)

        if (isRunning) {
            views.setViewVisibility(R.id.notif_collapsed_chronometer, View.VISIBLE)
            views.setViewVisibility(R.id.notif_collapsed_paused_text, View.GONE)
            views.setChronometer(R.id.notif_collapsed_chronometer, chronometerBase, null, true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                views.setChronometerCountDown(R.id.notif_collapsed_chronometer, true)
            }
            views.setTextViewText(R.id.notif_collapsed_primary_btn, "⏸ Pause")
        } else {
            views.setChronometer(
                R.id.notif_collapsed_chronometer,
                SystemClock.elapsedRealtime(),
                null,
                false,
            )
            views.setViewVisibility(R.id.notif_collapsed_chronometer, View.GONE)
            views.setViewVisibility(R.id.notif_collapsed_paused_text, View.VISIBLE)
            views.setTextViewText(R.id.notif_collapsed_paused_text, pausedLabel)
            views.setTextViewText(R.id.notif_collapsed_primary_btn, "▶ Resume")
        }

        views.setOnClickPendingIntent(R.id.notif_collapsed_primary_btn, primaryActionPendingIntent)
        return views
    }

    private fun buildExpandedViews(
        context: Context,
        isRunning: Boolean,
        isBreak: Boolean,
        title: String,
        phaseLabel: String,
        phaseBgRes: Int,
        phaseTextColor: Int,
        chronometerBase: Long,
        pausedLabel: String,
        safeTotal: Int,
        elapsedProgress: Int,
        primaryActionPendingIntent: PendingIntent,
        resetPendingIntent: PendingIntent,
    ): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.notification_pomodoro_expanded)
        views.setTextViewText(R.id.notif_expanded_title, title)
        views.setTextViewText(R.id.notif_expanded_phase, phaseLabel)
        views.setTextColor(R.id.notif_expanded_phase, phaseTextColor)
        views.setInt(R.id.notif_expanded_phase, "setBackgroundResource", phaseBgRes)

        if (isRunning) {
            views.setViewVisibility(R.id.notif_expanded_chronometer, View.VISIBLE)
            views.setViewVisibility(R.id.notif_expanded_paused_text, View.GONE)
            views.setChronometer(R.id.notif_expanded_chronometer, chronometerBase, null, true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                views.setChronometerCountDown(R.id.notif_expanded_chronometer, true)
            }
            views.setTextViewText(R.id.notif_expanded_primary_btn, "⏸ Pause")
        } else {
            views.setChronometer(
                R.id.notif_expanded_chronometer,
                SystemClock.elapsedRealtime(),
                null,
                false,
            )
            views.setViewVisibility(R.id.notif_expanded_chronometer, View.GONE)
            views.setViewVisibility(R.id.notif_expanded_paused_text, View.VISIBLE)
            views.setTextViewText(R.id.notif_expanded_paused_text, pausedLabel)
            views.setTextViewText(R.id.notif_expanded_primary_btn, "▶ Resume")
        }

        if (isBreak) {
            views.setViewVisibility(R.id.notif_progress_focus, View.GONE)
            views.setViewVisibility(R.id.notif_progress_break, View.VISIBLE)
            views.setProgressBar(R.id.notif_progress_break, safeTotal, elapsedProgress, false)
        } else {
            views.setViewVisibility(R.id.notif_progress_focus, View.VISIBLE)
            views.setViewVisibility(R.id.notif_progress_break, View.GONE)
            views.setProgressBar(R.id.notif_progress_focus, safeTotal, elapsedProgress, false)
        }

        views.setTextColor(R.id.notif_expanded_primary_btn, Color.WHITE)
        views.setOnClickPendingIntent(R.id.notif_expanded_primary_btn, primaryActionPendingIntent)
        views.setOnClickPendingIntent(R.id.notif_expanded_reset_btn, resetPendingIntent)
        return views
    }

    private fun ensureChannel(manager: NotificationManager) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        if (manager.getNotificationChannel(LEGACY_CHANNEL_ID) != null) {
            manager.deleteNotificationChannel(LEGACY_CHANNEL_ID)
        }
        val existing = manager.getNotificationChannel(CHANNEL_ID)
        if (existing != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            CHANNEL_NAME,
            NotificationManager.IMPORTANCE_DEFAULT,
        ).apply {
            description = CHANNEL_DESCRIPTION
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            enableVibration(false)
            setSound(null, null)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun buildReceiverPendingIntent(
        context: Context,
        action: String,
        requestCode: Int,
    ): PendingIntent {
        val intent = Intent(context, PomodoroNotificationReceiver::class.java).apply {
            this.action = action
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun formatTime(seconds: Int): String {
        val clamped = seconds.coerceAtLeast(0)
        val mins = clamped / 60
        val secs = clamped % 60
        return String.format(Locale.US, "%02d:%02d", mins, secs)
    }
}
