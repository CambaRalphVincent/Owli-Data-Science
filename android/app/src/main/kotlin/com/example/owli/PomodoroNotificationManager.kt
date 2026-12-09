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

/**
 * Pure native Android Live Pomodoro notification manager.
 *
 * Renders an ongoing, silent, lock-screen visible countdown notification
 * using Android's native chronometer (zero per-second battery spam) whenever
 * a Pomodoro session is active — even when the Floating Study Bubble is off.
 */
object PomodoroNotificationManager {
    private const val LEGACY_CHANNEL_ID = "owli_pomodoro_live"
    const val CHANNEL_ID = "owli_pomodoro_live_v2"
    private const val CHANNEL_NAME = "Live Pomodoro Timer"
    private const val CHANNEL_DESCRIPTION =
        "Live countdown timer and quick controls for active Owli Pomodoro sessions."
    private const val NOTIFICATION_ID = 4209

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

        val openIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val openPendingIntent = PendingIntent.getActivity(
            context,
            REQUEST_OPEN_APP,
            openIntent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }

        val title = if (isBreak) "Owli Break Time" else "Owli Focus Session"
        val accentColor = if (isBreak) {
            Color.parseColor("#22D3EE")
        } else {
            Color.parseColor("#7C2AE8")
        }

        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setColor(accentColor)
            .setContentTitle(title)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_PROGRESS)
            .setContentIntent(openPendingIntent)
            .setProgress(safeTotal, elapsedProgress, false)

        if (isRunning) {
            val targetEndMs = endTimeMs?.takeIf { it > 0L }
                ?: (now + clampedRemaining * 1000L)
            builder
                .setContentText(
                    if (isBreak) {
                        "Recharge before your next focus block"
                    } else {
                        "Stay focused • Tap to open Owli"
                    },
                )
                .setShowWhen(true)
                .setWhen(targetEndMs)
                .setUsesChronometer(true)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
            builder.addAction(
                buildAction(
                    context = context,
                    label = "Pause",
                    action = PomodoroNotificationReceiver.ACTION_PAUSE,
                    requestCode = REQUEST_PAUSE,
                ),
            )
        } else {
            builder
                .setContentText("Paused • ${formatTime(clampedRemaining)} remaining")
                .setShowWhen(false)
                .setUsesChronometer(false)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(false)
            }
            builder.addAction(
                buildAction(
                    context = context,
                    label = "Resume",
                    action = PomodoroNotificationReceiver.ACTION_RESUME,
                    requestCode = REQUEST_RESUME,
                ),
            )
        }

        builder.addAction(
            buildAction(
                context = context,
                label = "Reset",
                action = PomodoroNotificationReceiver.ACTION_RESET,
                requestCode = REQUEST_RESET,
            ),
        )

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

    private fun buildAction(
        context: Context,
        label: String,
        action: String,
        requestCode: Int,
    ): Notification.Action {
        val intent = Intent(context, PomodoroNotificationReceiver::class.java).apply {
            this.action = action
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        return Notification.Action.Builder(null, label, pendingIntent).build()
    }

    private fun formatTime(seconds: Int): String {
        val clamped = seconds.coerceAtLeast(0)
        val mins = clamped / 60
        val secs = clamped % 60
        return String.format(java.util.Locale.US, "%02d:%02d", mins, secs)
    }
}
