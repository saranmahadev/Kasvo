package dev.kasvo.kasvo

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.HapticFeedbackConstants
import android.view.accessibility.AccessibilityManager

/** Plays the cue sounds and touches. Needs no permission. */
class Cues(private val activity: Activity) {
    private val pool = SoundPool.Builder()
        .setMaxStreams(1)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build(),
        )
        .build()

    private val sounds = mapOf(
        "saved" to pool.load(activity, R.raw.drop, 1),
        "cleared" to pool.load(activity, R.raw.settle, 1),
        "reward" to pool.load(activity, R.raw.bloom, 1),
        "undone" to pool.load(activity, R.raw.lift, 1),
    )
    private var playing = 0

    fun feel(cue: String, sound: Boolean, haptic: Boolean) {
        if (haptic) touch(cue)
        if (sound) sounds[cue]?.let { play(it) }
    }

    private fun play(id: Int) {
        val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val access = activity.getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
        // Silent and vibrate stay quiet, and a screen reader is never talked over.
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        if (access.isTouchExplorationEnabled) return
        pool.stop(playing)
        playing = pool.play(id, 0.8f, 0.8f, 1, 0, 1f)
    }

    // The view follows the phone's own touch feedback setting.
    private fun touch(cue: String) {
        val view = activity.window.decorView
        val modern = Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
        val confirm =
            if (modern) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.CONTEXT_CLICK
        val constant = when (cue) {
            "tick" -> HapticFeedbackConstants.KEYBOARD_TAP
            "saved", "cleared", "reward" -> confirm
            "undone" -> HapticFeedbackConstants.CONTEXT_CLICK
            "refused" ->
                if (modern) HapticFeedbackConstants.REJECT else HapticFeedbackConstants.LONG_PRESS
            else -> HapticFeedbackConstants.LONG_PRESS
        }
        view.performHapticFeedback(constant)
        if (cue == "reward") {
            Handler(Looper.getMainLooper()).postDelayed({ view.performHapticFeedback(confirm) }, 120)
        }
    }

    fun release() = pool.release()
}
