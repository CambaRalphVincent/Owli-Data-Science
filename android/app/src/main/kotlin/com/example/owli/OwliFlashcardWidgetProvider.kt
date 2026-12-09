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
import org.json.JSONObject

/**
 * Interactive Cosmic Android Home Screen Widget for quick spaced-repetition
 * flashcard review.
 *
 * Reuses the cached due flashcards and streak days persisted in
 * `owli_study_bubble_prefs`, supports tap-to-flip, Prev/Next browsing, and
 * real SRS rating (`Got It ✓` / `Still Learning`) that syncs back into Owli.
 */
class OwliFlashcardWidgetProvider : AppWidgetProvider() {

    private data class WidgetFlashcard(
        val deckId: String,
        val deckTitle: String,
        val cardId: String,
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
        if (action !in SUPPORTED_ACTIONS) return

        val appWidgetId = intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
        if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

        val appContext = context.applicationContext
        val cards = loadCachedCards(appContext).toMutableList()
        val prefs = appContext.getSharedPreferences(
            StudyBubbleService.PREFS_NAME,
            Context.MODE_PRIVATE,
        )

        when (action) {
            ACTION_FLIP -> {
                if (cards.isNotEmpty()) {
                    val currentlyFlipped = prefs.getBoolean(flippedKey(appWidgetId), false)
                    prefs.edit().putBoolean(flippedKey(appWidgetId), !currentlyFlipped).apply()
                    OwliSoundManager.play(appContext, OwliSoundManager.SOUND_FLIP)
                }
                val manager = AppWidgetManager.getInstance(appContext)
                updateSingleWidget(appContext, manager, appWidgetId)
            }
            ACTION_PREV -> {
                if (cards.size > 1) {
                    val currentIndex = prefs.getInt(indexKey(appWidgetId), 0)
                    val prevIndex = ((currentIndex - 1) % cards.size + cards.size) % cards.size
                    prefs.edit()
                        .putInt(indexKey(appWidgetId), prevIndex)
                        .putBoolean(flippedKey(appWidgetId), false)
                        .apply()
                }
                val manager = AppWidgetManager.getInstance(appContext)
                updateSingleWidget(appContext, manager, appWidgetId)
            }
            ACTION_NEXT -> {
                if (cards.size > 1) {
                    val currentIndex = prefs.getInt(indexKey(appWidgetId), 0)
                    val nextIndex = ((currentIndex + 1) % cards.size + cards.size) % cards.size
                    prefs.edit()
                        .putInt(indexKey(appWidgetId), nextIndex)
                        .putBoolean(flippedKey(appWidgetId), false)
                        .apply()
                }
                val manager = AppWidgetManager.getInstance(appContext)
                updateSingleWidget(appContext, manager, appWidgetId)
            }
            ACTION_RATE_GOT_IT, ACTION_RATE_STILL_LEARNING -> {
                if (cards.isEmpty()) {
                    refreshAllWidgets(appContext)
                    return
                }
                val currentIndex = prefs.getInt(indexKey(appWidgetId), 0)
                val safeIndex = ((currentIndex % cards.size) + cards.size) % cards.size
                val ratedCard = cards.removeAt(safeIndex)
                val ratingResult = if (action == ACTION_RATE_GOT_IT) "gotIt" else "stillLearning"
                if (action == ACTION_RATE_GOT_IT) {
                    OwliSoundManager.play(appContext, OwliSoundManager.SOUND_GOT_IT)
                }

                if (ratedCard.deckId.isNotBlank() && ratedCard.cardId.isNotBlank()) {
                    StudyBubbleService.appendPendingRating(
                        context = appContext,
                        deckId = ratedCard.deckId,
                        cardId = ratedCard.cardId,
                        result = ratingResult,
                    )
                    StudyBubbleService.ratingListener?.invoke(
                        ratedCard.deckId,
                        ratedCard.cardId,
                        ratingResult,
                    )
                }

                persistCards(appContext, cards)
                val nextIndex = if (cards.isEmpty()) 0 else safeIndex % cards.size
                prefs.edit()
                    .putInt(indexKey(appWidgetId), nextIndex)
                    .putBoolean(flippedKey(appWidgetId), false)
                    .apply()

                refreshAllWidgets(appContext)
                StudyBubbleService.refreshCardsFromExternalAction()
            }
        }
    }

    companion object {
        const val ACTION_FLIP = "com.example.owli.widget.ACTION_FLIP"
        const val ACTION_PREV = "com.example.owli.widget.ACTION_PREV"
        const val ACTION_NEXT = "com.example.owli.widget.ACTION_NEXT"
        const val ACTION_RATE_GOT_IT = "com.example.owli.widget.ACTION_RATE_GOT_IT"
        const val ACTION_RATE_STILL_LEARNING = "com.example.owli.widget.ACTION_RATE_STILL_LEARNING"

        private val SUPPORTED_ACTIONS = setOf(
            ACTION_FLIP,
            ACTION_PREV,
            ACTION_NEXT,
            ACTION_RATE_GOT_IT,
            ACTION_RATE_STILL_LEARNING,
        )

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
                appWidgetId * 20 + 1,
                launchIntent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )

            val streakLabel = if (streakDays > 0) "🔥 ${streakDays}d" else "🔥 Start streak"
            views.setTextViewText(R.id.widget_streak_pill, streakLabel)
            views.setOnClickPendingIntent(R.id.widget_header, launchPendingIntent)

            if (cards.isEmpty()) {
                views.setTextViewText(R.id.widget_deck_title, "Owli Flashcards")
                views.setTextViewText(R.id.widget_card_side, "ALL CAUGHT UP ✨")
                views.setTextColor(R.id.widget_card_side, Color.parseColor("#7C2AE8"))
                views.setInt(
                    R.id.widget_card_side,
                    "setBackgroundResource",
                    R.drawable.widget_side_front_pill_bg,
                )
                views.setTextViewText(
                    R.id.widget_card_text,
                    "All caught up! ✨\nOpen Owli to sync more flashcards",
                )
                views.setViewVisibility(R.id.widget_front_actions_row, View.GONE)
                views.setViewVisibility(R.id.widget_back_actions_row, View.GONE)
                views.setViewVisibility(R.id.widget_empty_actions_row, View.VISIBLE)
                views.setOnClickPendingIntent(R.id.widget_card_face, launchPendingIntent)
                views.setOnClickPendingIntent(R.id.widget_btn_open_owli, launchPendingIntent)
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

                val flipPendingIntent = buildWidgetActionPendingIntent(
                    context = context,
                    appWidgetId = appWidgetId,
                    action = ACTION_FLIP,
                    requestCode = appWidgetId * 20 + 2,
                )
                views.setOnClickPendingIntent(R.id.widget_card_face, flipPendingIntent)
                views.setViewVisibility(R.id.widget_empty_actions_row, View.GONE)

                if (isFlipped) {
                    views.setTextViewText(R.id.widget_card_side, "BACK · ANSWER")
                    views.setTextColor(R.id.widget_card_side, Color.parseColor("#B45309"))
                    views.setInt(
                        R.id.widget_card_side,
                        "setBackgroundResource",
                        R.drawable.widget_side_back_pill_bg,
                    )
                    views.setTextViewText(R.id.widget_card_text, card.back)

                    val stillLearningPendingIntent = buildWidgetActionPendingIntent(
                        context = context,
                        appWidgetId = appWidgetId,
                        action = ACTION_RATE_STILL_LEARNING,
                        requestCode = appWidgetId * 20 + 5,
                    )
                    val gotItPendingIntent = buildWidgetActionPendingIntent(
                        context = context,
                        appWidgetId = appWidgetId,
                        action = ACTION_RATE_GOT_IT,
                        requestCode = appWidgetId * 20 + 6,
                    )

                    views.setViewVisibility(R.id.widget_front_actions_row, View.GONE)
                    views.setViewVisibility(R.id.widget_back_actions_row, View.VISIBLE)
                    views.setOnClickPendingIntent(
                        R.id.widget_btn_still_learning,
                        stillLearningPendingIntent,
                    )
                    views.setOnClickPendingIntent(R.id.widget_btn_got_it, gotItPendingIntent)
                } else {
                    views.setTextViewText(R.id.widget_card_side, "FRONT · QUESTION")
                    views.setTextColor(R.id.widget_card_side, Color.parseColor("#7C2AE8"))
                    views.setInt(
                        R.id.widget_card_side,
                        "setBackgroundResource",
                        R.drawable.widget_side_front_pill_bg,
                    )
                    views.setTextViewText(R.id.widget_card_text, card.front)

                    val hasMultipleCards = cards.size > 1
                    val navTextColor = if (hasMultipleCards) {
                        Color.parseColor("#E6DCFF")
                    } else {
                        Color.parseColor("#8A73C4")
                    }
                    views.setTextColor(R.id.widget_btn_prev, navTextColor)
                    views.setTextColor(R.id.widget_btn_next, navTextColor)

                    val prevPendingIntent = buildWidgetActionPendingIntent(
                        context = context,
                        appWidgetId = appWidgetId,
                        action = ACTION_PREV,
                        requestCode = appWidgetId * 20 + 3,
                    )
                    val nextPendingIntent = buildWidgetActionPendingIntent(
                        context = context,
                        appWidgetId = appWidgetId,
                        action = ACTION_NEXT,
                        requestCode = appWidgetId * 20 + 4,
                    )

                    views.setViewVisibility(R.id.widget_front_actions_row, View.VISIBLE)
                    views.setViewVisibility(R.id.widget_back_actions_row, View.GONE)
                    views.setOnClickPendingIntent(R.id.widget_btn_prev, prevPendingIntent)
                    views.setOnClickPendingIntent(R.id.widget_btn_flip, flipPendingIntent)
                    views.setOnClickPendingIntent(R.id.widget_btn_next, nextPendingIntent)
                }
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
                            deckId = obj.optString("deckId", "").trim(),
                            deckTitle = obj.optString("deckTitle", "Owli Flashcards").trim(),
                            cardId = obj.optString("cardId", "").trim(),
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

        private fun persistCards(context: Context, cards: List<WidgetFlashcard>) {
            val array = JSONArray()
            for (card in cards) {
                array.put(
                    JSONObject()
                        .put("deckId", card.deckId)
                        .put("deckTitle", card.deckTitle)
                        .put("cardId", card.cardId)
                        .put("front", card.front)
                        .put("back", card.back),
                )
            }
            StudyBubbleService.saveDueCardsJson(context, array.toString())
        }
    }
}
