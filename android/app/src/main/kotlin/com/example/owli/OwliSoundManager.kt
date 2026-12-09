package com.example.owli

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.SystemClock

/**
 * Lightweight native Android sound effects engine backed by [SoundPool].
 *
 * Preloads Owli's 6 subtle Cosmic WAV clips eagerly via [preload] (with an
 * [SoundPool.OnLoadCompleteListener] fallback for cold starts) and respects:
 * 1. The persisted user toggle in `owli_study_bubble_prefs` (`sound_effects_enabled`).
 * 2. The system ringer mode ([AudioManager.RINGER_MODE_NORMAL] only; automatically
 *    silent on vibrate or mute).
 */
object OwliSoundManager {
    private const val PREFS_NAME = StudyBubbleService.PREFS_NAME
    private const val KEY_SOUND_EFFECTS_ENABLED = "sound_effects_enabled"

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

    fun isEnabled(context: Context): Boolean {
        val prefs = context.applicationContext.getSharedPreferences(
            PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        return prefs.getBoolean(KEY_SOUND_EFFECTS_ENABLED, true)
    }

    fun setEnabled(context: Context, enabled: Boolean) {
        val prefs = context.applicationContext.getSharedPreferences(
            PREFS_NAME,
            Context.MODE_PRIVATE,
        )
        prefs.edit().putBoolean(KEY_SOUND_EFFECTS_ENABLED, enabled).apply()
    }

    fun play(context: Context, soundKey: String) {
        val appContext = context.applicationContext
        if (!isEnabled(appContext)) return
        if (!isRingerNormal(appContext)) return

        val volume = volumeForKey(soundKey) ?: return

        if (soundKey == SOUND_POMODORO_DONE) {
            val nowElapsed = SystemClock.elapsedRealtime()
            synchronized(lock) {
                if (nowElapsed - lastPomodoroDoneElapsedMs < POMODORO_DEBOUNCE_MS) {
                    return
                }
                lastPomodoroDoneElapsedMs = nowElapsed
            }
        }

        try {
            synchronized(lock) {
                val pool = ensurePoolInitializedLocked(appContext)
                val sampleId = keyToSoundId[soundKey] ?: return
                if (loadedSampleIds.contains(sampleId)) {
                    pool.play(sampleId, volume, volume, 1, 0, 1.0f)
                } else {
                    pendingSoundId = sampleId
                }
            }
        } catch (_: Exception) {
            // Audio playback is best-effort and must never disrupt UI or services.
        }
    }

    private fun isRingerNormal(context: Context): Boolean {
        val audioManager = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return false
        return audioManager.ringerMode == AudioManager.RINGER_MODE_NORMAL
    }

    private fun volumeForKey(soundKey: String): Float? {
        return when (soundKey) {
            SOUND_FLIP -> 0.65f
            SOUND_GOT_IT -> 0.72f
            SOUND_DECK_COMPLETE -> 0.75f
            SOUND_POMODORO_DONE -> 0.80f
            SOUND_POP -> 0.70f
            SOUND_HOOT -> 0.74f
            else -> null
        }
    }

    private fun volumeForSoundIdLocked(sampleId: Int): Float {
        for ((key, id) in keyToSoundId) {
            if (id == sampleId) {
                return volumeForKey(key) ?: 0.70f
            }
        }
        return 0.70f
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
            var vol = 0.70f
            synchronized(lock) {
                loadedSampleIds.add(sampleId)
                if (pendingSoundId == sampleId) {
                    pendingSoundId = null
                    shouldPlay = true
                    vol = volumeForSoundIdLocked(sampleId)
                }
            }
            if (shouldPlay) {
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
