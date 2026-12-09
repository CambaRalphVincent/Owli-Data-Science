package com.example.owli

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray

/**
 * Interactive Cosmic Android Home Screen Widget for quick flashcard review.
 *
 * Reuses the cached due flashcards and streak days persisted in
 * `owli_study_bubble_prefs` and maintains per-widget card index & flip state.
 */
class OwliFlashcardWidgetProvider : AppWidgetProvider() {

    private data class WidgetFlashcard(
        val deckTitle: String,
        val front: String,
        val back: String,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        val prefs = context.getSharedPreferences(
            StudyBubbleService.PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        val editor = prefs.edit()
        for (appWidgetId in appWidgetIds) {
            editor.remove(indexKey(appWidgetId))
            editor.remove(flippedKey(appWidgetId))
        }
        editor.apply()
        super.onDeleted(context, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action ?: return
        if (action != ACTION_FLIP && action != ACTION_NEXT) return

        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val appContext = context.applicationContext
        val cards = loadCachedCards(appContext)
        val prefs = appContext.getSharedPreferences(
            StudyBubbleService.PREFS_NAME,
            Context.MODE_PRIVATE,
        )

        when (action) {
            ACTION_FLIP -> {
                if (cards.isNotEmpty()) {
                    val currentlyFlipped = prefs.getBoolean(flippedKey(appWidgetId), false)
                    prefs.edit().putBoolean(flippedKey(appWidgetId), !currentlyFlipped).apply()
                }
            }
            ACTION_NEXT -> {
                if (cards.isNotEmpty()) {
                    val currentIndex = prefs.getInt(indexKey(appWidgetId), 0)
                    val nextIndex = ((currentIndex + 1) % cards.size + cards.size) % cards.size
                    prefs.edit()
                        .putInt(indexKey(appWidgetId), nextIndex)
                        .putBoolean(flippedKey(appWidgetId), false)
                        .apply()
                }
            }
        }

        val manager = AppWidgetManager.getInstance(appContext)
        updateSingleWidget(appContext, manager, appWidgetId)
    }

    companion object {
        const val ACTION_FLIP = "com.example.owli.widget.ACTION_FLIP"
        const val ACTION_NEXT = "com.example.owli.widget.ACTION_NEXT"

        private const val KEY_INDEX_PREFIX = "widget_current_index_"
        private const val KEY_FLIPPED_PREFIX = "widget_is_flipped_"

        private fun indexKey(appWidgetId: Int): String = "$KEY_INDEX_PREFIX$appWidgetId"
        private fun flippedKey(appWidgetId: Int): String = "$KEY_FLIPPED_PREFIX$appWidgetId"

        fun refreshAllWidgets(context: Context) {
            val appContext = context.applicationContext
            val manager = AppWidgetManager.getInstance(appContext)
            val component = ComponentName(appContext, OwliFlashcardWidgetProvider::class.java)
            val appWidgetIds = manager.getAppWidgetIds(component)
            if (appWidgetIds.isEmpty()) return
            for (appWidgetId in appWidgetIds) {
                updateSingleWidget(appContext, manager, appWidgetId)
            }
        }

        private fun updateSingleWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_owli_flashcard)
            val cards = loadCachedCards(context)
            val streakDays = StudyBubbleService.readStreakDays(context)
            val prefs = context.getSharedPreferences(
                StudyBubbleService.PREFS_NAME,
                Context.MODE_PRIVATE,
            )

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            val launchPendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId * 10 + 1,
                launchIntent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

            views.setTextViewText(R.id.widget_streak_pill, "🔥 ${streakDays}d")
            views.setOnClickPendingIntent(R.id.widget_header, launchPendingIntent)

            if (cards.isEmpty()) {
                views.setTextViewText(R.id.widget_deck_title, "Owli Flashcards")
                views.setTextViewText(R.id.widget_card_side, "ALL CAUGHT UP")
                views.setTextColor(R.id.widget_card_side, Color.parseColor("#6D28D9"))
                views.setTextViewText(
                    R.id.widget_card_text,
                    "Tap to open Owli and review or create flashcards.",
                )
                views.setViewVisibility(R.id.widget_actions_row, View.GONE)
                views.setOnClickPendingIntent(R.id.widget_card_face, launchPendingIntent)
            } else {
                val rawIndex = prefs.getInt(indexKey(appWidgetId), 0)
                val safeIndex = ((rawIndex % cards.size) + cards.size) % cards.size
                if (safeIndex != rawIndex) {
                    prefs.edit().putInt(indexKey(appWidgetId), safeIndex).apply()
                }
                val isFlipped = prefs.getBoolean(flippedKey(appWidgetId), false)
                val card = cards[safeIndex]

                val headerTitle = if (card.deckTitle.isNotBlank()) {
                    "${card.deckTitle} • ${safeIndex + 1}/${cards.size}"
                } else {
                    "Owli Flashcards • ${safeIndex + 1}/${cards.size}"
                }
                views.setTextViewText(R.id.widget_deck_title, headerTitle)

                if (isFlipped) {
                    views.setTextViewText(R.id.widget_card_side, "BACK · ANSWER")
                    views.setTextColor(R.id.widget_card_side, Color.parseColor("#059669"))
                    views.setTextViewText(R.id.widget_card_text, card.back)
                } else {
                    views.setTextViewText(R.id.widget_card_side, "FRONT · QUESTION")
                    views.setTextColor(R.id.widget_card_side, Color.parseColor("#6D28D9"))
                    views.setTextViewText(R.id.widget_card_text, card.front)
                }

                val flipPendingIntent = buildWidgetActionPendingIntent(
                    context = context,
                    appWidgetId = appWidgetId,
                    action = ACTION_FLIP,
                    requestCode = appWidgetId * 10 + 2,
                )
                val nextPendingIntent = buildWidgetActionPendingIntent(
                    context = context,
                    appWidgetId = appWidgetId,
                    action = ACTION_NEXT,
                    requestCode = appWidgetId * 10 + 3,
                )

                views.setViewVisibility(R.id.widget_actions_row, View.VISIBLE)
                views.setOnClickPendingIntent(R.id.widget_card_face, flipPendingIntent)
                views.setOnClickPendingIntent(R.id.widget_btn_flip, flipPendingIntent)
                views.setOnClickPendingIntent(R.id.widget_btn_next, nextPendingIntent)
            }

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun buildWidgetActionPendingIntent(
            context: Context,
            appWidgetId: Int,
            action: String,
            requestCode: Int,
        ): PendingIntent {
            val intent = Intent(context, OwliFlashcardWidgetProvider::class.java).apply {
                this.action = action
                data = Uri.parse("owli://widget/$appWidgetId/$action")
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }

        private fun loadCachedCards(context: Context): List<WidgetFlashcard> {
            val raw = StudyBubbleService.readDueCardsJson(context)
            val result = mutableListOf<WidgetFlashcard>()
            try {
                val array = JSONArray(raw)
                for (i in 0 until array.length()) {
                    val obj = array.optJSONObject(i) ?: continue
                    val front = obj.optString("front").trim()
                    val back = obj.optString("back").trim()
                    if (front.isEmpty() && back.isEmpty()) continue
                    result.add(
                        WidgetFlashcard(
                            deckTitle = obj.optString("deckTitle", "Owli Flashcards").trim(),
                            front = front.ifEmpty { "(No question)" },
                            back = back.ifEmpty { "(No answer)" },
                        ),
                    )
                }
            } catch (_: Exception) {
                // Return empty list if cache JSON is malformed.
            }
            return result
        }
    }
}
