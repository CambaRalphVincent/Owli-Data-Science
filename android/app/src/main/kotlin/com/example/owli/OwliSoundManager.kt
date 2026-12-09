package com.example.owli

import android.content.Context
import android.content.SharedPreferences
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.SystemClock

/**
 * Lightweight native Android sound effects engine backed by [SoundPool].
 *
 * Preloads Owli's 6 subtle Cosmic WAV clips eagerly via [preload] (with an
 * [SoundPool.OnLoadCompleteListener] fallback for cold starts) and respects:
 * 1. Persisted master, category, and volume settings in `owli_study_bubble_prefs`.
 * 2. The system ringer mode ([AudioManager.RINGER_MODE_NORMAL] only; automatically
 *    silent on vibrate or mute).
 */
object OwliSoundManager {
    private const val PREFS_NAME = StudyBubbleService.PREFS_NAME
    private const val KEY_SOUND_EFFECTS_ENABLED = "sound_effects_enabled"
    private const val KEY_HAPTICS_ENABLED = "haptics_enabled"
    private const val KEY_SOUND_VOLUME = "sound_volume"
    private const val KEY_CAT_CARD_FLIP = "sfx_cat_card_flip"
    private const val KEY_CAT_MASTERY = "sfx_cat_mastery"
    private const val KEY_CAT_POMODORO = "sfx_cat_pomodoro"
    private const val KEY_CAT_MASCOT = "sfx_cat_mascot"

    const val DEFAULT_VOLUME = 0.85f

    const val SOUND_FLIP = "flip"
    const val SOUND_GOT_IT = "gotIt"
    const val SOUND_DECK_COMPLETE = "deckComplete"
    const val SOUND_POMODORO_DONE = "pomodoroDone"
    const val SOUND_POP = "pop"
    const val SOUND_HOOT = "hoot"

    private const val MAX_STREAMS = 4
    private const val POMODORO_DEBOUNCE_MS = 1200L

    private val lock = Any()
    private var soundPool: SoundPool? = null
    private val keyToSoundId = HashMap<String, Int>(6)
    private val loadedSampleIds: MutableSet<Int> = HashSet(6)
    private var pendingSoundId: Int? = null
    private var pendingVolume: Float = DEFAULT_VOLUME
    private var lastPomodoroDoneElapsedMs: Long = 0L

    /**
     * Eagerly initializes [SoundPool] and starts decoding all `.wav` resources
     * so clips are ready before the user's first interaction.
     */
    fun preload(context: Context) {
        val appContext = context.applicationContext
        try {
            synchronized(lock) {
                ensurePoolInitializedLocked(appContext)
            }
        } catch (_: Exception) {
            // Audio preloading is best-effort and must never disrupt startup.
        }
    }

    private fun prefs(context: Context): SharedPreferences {
        return context.applicationContext.getSharedPreferences(
            PREFS_NAME,
            Context.MODE_PRIVATE,
        )
    }

    fun isEnabled(context: Context): Boolean {
        return prefs(context).getBoolean(KEY_SOUND_EFFECTS_ENABLED, true)
    }

    fun setEnabled(context: Context, enabled: Boolean) {
        prefs(context).edit().putBoolean(KEY_SOUND_EFFECTS_ENABLED, enabled).apply()
    }

    fun getVolume(context: Context): Float {
        return prefs(context).getFloat(KEY_SOUND_VOLUME, DEFAULT_VOLUME).coerceIn(0f, 1f)
    }

    fun getSettings(context: Context): Map<String, Any> {
        val p = prefs(context)
        return mapOf(
            "masterEnabled" to p.getBoolean(KEY_SOUND_EFFECTS_ENABLED, true),
            "hapticsEnabled" to p.getBoolean(KEY_HAPTICS_ENABLED, true),
            "volume" to p.getFloat(KEY_SOUND_VOLUME, DEFAULT_VOLUME).coerceIn(0f, 1f).toDouble(),
            "cardFlip" to p.getBoolean(KEY_CAT_CARD_FLIP, true),
            "mastery" to p.getBoolean(KEY_CAT_MASTERY, true),
            "pomodoro" to p.getBoolean(KEY_CAT_POMODORO, true),
            "mascot" to p.getBoolean(KEY_CAT_MASCOT, true),
        )
    }

    fun updateSettings(
        context: Context,
        masterEnabled: Boolean? = null,
        hapticsEnabled: Boolean? = null,
        volume: Float? = null,
        cardFlip: Boolean? = null,
        mastery: Boolean? = null,
        pomodoro: Boolean? = null,
        mascot: Boolean? = null,
    ) {
        val editor = prefs(context).edit()
        if (masterEnabled != null) editor.putBoolean(KEY_SOUND_EFFECTS_ENABLED, masterEnabled)
        if (hapticsEnabled != null) editor.putBoolean(KEY_HAPTICS_ENABLED, hapticsEnabled)
        if (volume != null) editor.putFloat(KEY_SOUND_VOLUME, volume.coerceIn(0f, 1f))
        if (cardFlip != null) editor.putBoolean(KEY_CAT_CARD_FLIP, cardFlip)
        if (mastery != null) editor.putBoolean(KEY_CAT_MASTERY, mastery)
        if (pomodoro != null) editor.putBoolean(KEY_CAT_POMODORO, pomodoro)
        if (mascot != null) editor.putBoolean(KEY_CAT_MASCOT, mascot)
        editor.apply()
    }

    fun play(context: Context, soundKey: String) {
        val appContext = context.applicationContext
        val p = prefs(appContext)
        if (!p.getBoolean(KEY_SOUND_EFFECTS_ENABLED, true)) return
        if (!isCategoryEnabled(p, soundKey)) return
        if (!isRingerNormal(appContext)) return

        val volume = p.getFloat(KEY_SOUND_VOLUME, DEFAULT_VOLUME).coerceIn(0f, 1f)
        if (volume <= 0f) return

        if (soundKey == SOUND_POMODORO_DONE) {
            val nowElapsed = SystemClock.elapsedRealtime()
            synchronized(lock) {
                if (nowElapsed - lastPomodoroDoneElapsedMs < POMODORO_DEBOUNCE_MS) {
                    return
                }
                lastPomodoroDoneElapsedMs = nowElapsed
            }
        }

        playInternal(appContext, soundKey, volume)
    }

    /**
     * Plays a tapped preview clip at the current `sound_volume`, bypassing the
     * category toggle so users can audition any sound while configuring, while
     * still respecting [AudioManager.RINGER_MODE_NORMAL].
     */
    fun playPreview(context: Context, soundKey: String) {
        val appContext = context.applicationContext
        if (!isRingerNormal(appContext)) return
        val volume = getVolume(appContext)
        if (volume <= 0f) return
        playInternal(appContext, soundKey, volume)
    }

    private fun playInternal(appContext: Context, soundKey: String, volume: Float) {
        try {
            synchronized(lock) {
                val pool = ensurePoolInitializedLocked(appContext)
                val sampleId = keyToSoundId[soundKey] ?: return
                if (loadedSampleIds.contains(sampleId)) {
                    pool.play(sampleId, volume, volume, 1, 0, 1.0f)
                } else {
                    pendingSoundId = sampleId
                    pendingVolume = volume
                }
            }
        } catch (_: Exception) {
            // Audio playback is best-effort and must never disrupt UI or services.
        }
    }

    private fun isCategoryEnabled(prefs: SharedPreferences, soundKey: String): Boolean {
        return when (soundKey) {
            SOUND_FLIP -> prefs.getBoolean(KEY_CAT_CARD_FLIP, true)
            SOUND_GOT_IT, SOUND_DECK_COMPLETE -> prefs.getBoolean(KEY_CAT_MASTERY, true)
            SOUND_POMODORO_DONE -> prefs.getBoolean(KEY_CAT_POMODORO, true)
            SOUND_HOOT, SOUND_POP -> prefs.getBoolean(KEY_CAT_MASCOT, true)
            else -> false
        }
    }

    private fun isRingerNormal(context: Context): Boolean {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return false
        return audioManager.ringerMode == AudioManager.RINGER_MODE_NORMAL
    }

    private fun ensurePoolInitializedLocked(appContext: Context): SoundPool {
        val existing = soundPool
        if (existing != null) return existing

        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        val pool = SoundPool.Builder()
            .setMaxStreams(MAX_STREAMS)
            .setAudioAttributes(attrs)
            .build()

        pool.setOnLoadCompleteListener { loadedPool, sampleId, status ->
            if (status != 0) return@setOnLoadCompleteListener
            var shouldPlay = false
            var vol = DEFAULT_VOLUME
            synchronized(lock) {
                loadedSampleIds.add(sampleId)
                if (pendingSoundId == sampleId) {
                    pendingSoundId = null
                    shouldPlay = true
                    vol = pendingVolume.coerceIn(0f, 1f)
                }
            }
            if (shouldPlay && vol > 0f) {
                try {
                    loadedPool.play(sampleId, vol, vol, 1, 0, 1.0f)
                } catch (_: Exception) {
                    // Best-effort playback.
                }
            }
        }

        keyToSoundId[SOUND_FLIP] = pool.load(appContext, R.raw.sfx_card_flip, 1)
        keyToSoundId[SOUND_GOT_IT] = pool.load(appContext, R.raw.sfx_got_it, 1)
        keyToSoundId[SOUND_DECK_COMPLETE] = pool.load(appContext, R.raw.sfx_deck_complete, 1)
        keyToSoundId[SOUND_POMODORO_DONE] = pool.load(appContext, R.raw.sfx_pomodoro_done, 1)
        keyToSoundId[SOUND_POP] = pool.load(appContext, R.raw.sfx_bubble_pop, 1)
        keyToSoundId[SOUND_HOOT] = pool.load(appContext, R.raw.sfx_owl_hoot, 1)

        soundPool = pool
        return pool
    }
}
