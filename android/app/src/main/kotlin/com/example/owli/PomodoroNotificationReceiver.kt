package com.example.owli

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * Handles inline quick actions (Pause, Resume, Reset) tapped directly from the
 * Live Pomodoro lock-screen & status-bar notification.
 */
class PomodoroNotificationReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        val appContext = context.applicationContext
        val current = StudyBubbleService.readPomodoroSnapshot(appContext)
        val now = System.currentTimeMillis()
        val defaultTotalSec = DEFAULT_FOCUS_MINUTES * 60

        var nextActive = current.isActive
        var nextRunning = current.isRunning
        var nextIsBreak = current.isBreak
        var nextTotalSec = if (current.totalSeconds > 0) current.totalSeconds else defaultTotalSec
        var nextRemainingSec = current.remainingSeconds
        var nextEndTimeMs: Long? = null

        when (action) {
            ACTION_PAUSE -> {
                if (!current.isActive) {
                    PomodoroNotificationManager.cancel(appContext)
                    return
                }
                val computedRemaining = if (current.isRunning && current.endTimeMs != null && current.endTimeMs > 0L) {
                    val diffMs = current.endTimeMs - now
                    if (diffMs <= 0L) 0 else ((diffMs + 999L) / 1000L).toInt()
                } else {
                    current.remainingSeconds.coerceAtLeast(0)
                }
                if (computedRemaining <= 0) {
                    nextActive = false
                    nextRunning = false
                    nextIsBreak = false
                    nextTotalSec = defaultTotalSec
                    nextRemainingSec = defaultTotalSec
                    nextEndTimeMs = null
                } else {
                    nextActive = true
                    nextRunning = false
                    nextRemainingSec = computedRemaining
                    nextEndTimeMs = null
                }
            }
            ACTION_RESUME -> {
                val effectiveRemaining = if (current.remainingSeconds > 0) {
                    current.remainingSeconds
                } else {
                    nextTotalSec
                }
                nextActive = true
                nextRunning = true
                nextRemainingSec = effectiveRemaining
                nextEndTimeMs = now + effectiveRemaining * 1000L
            }
            ACTION_RESET -> {
                nextActive = false
                nextRunning = false
                nextIsBreak = false
                nextTotalSec = defaultTotalSec
                nextRemainingSec = defaultTotalSec
                nextEndTimeMs = null
            }
            else -> return
        }

        StudyBubbleService.savePomodoroState(
            context = appContext,
            isActive = nextActive,
            isRunning = nextRunning,
            isBreak = nextIsBreak,
            remainingSeconds = nextRemainingSec,
            totalSeconds = nextTotalSec,
            endTimeMs = nextEndTimeMs,
            markPendingSync = true,
        )

        PomodoroNotificationManager.updateFromState(
            context = appContext,
            isActive = nextActive,
            isRunning = nextRunning,
            isBreak = nextIsBreak,
            remainingSeconds = nextRemainingSec,
            totalSeconds = nextTotalSec,
            endTimeMs = nextEndTimeMs,
        )

        StudyBubbleService.refreshPomodoroFromExternalAction()
        StudyBubbleService.pomodoroActionListener?.invoke()
    }

    companion object {
        const val ACTION_PAUSE = "com.example.owli.action.POMODORO_PAUSE"
        const val ACTION_RESUME = "com.example.owli.action.POMODORO_RESUME"
        const val ACTION_RESET = "com.example.owli.action.POMODORO_RESET"
        private const val DEFAULT_FOCUS_MINUTES = 25
    }
}
