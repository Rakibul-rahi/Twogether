package com.couple.couple

import android.content.Context
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FlutterFragmentActivity is required by local_auth (biometric prompt).
class MainActivity : FlutterFragmentActivity() {
    // "Love received while the app is open": a heartbeat vibration and the phone's notification sound.
    // Both follow the phone's own settings (silent mode mutes the sound).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "couple/alert").setMethodCallHandler { call, result ->
            if (call.method == "love") {
                try {
                    heartbeat()
                    RingtoneManager.getRingtone(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION))?.play()
                } catch (_: Exception) {
                    // Best effort: a missing vibrator or sound must never crash the app.
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    private fun heartbeat() {
        val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
        }
        if (vibrator == null || !vibrator.hasVibrator()) return
        // lub ... dub ... (pause) lub ... dub
        val pattern = longArrayOf(0, 70, 110, 110, 450, 70, 110, 110)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(pattern, -1)
        }
    }
}
