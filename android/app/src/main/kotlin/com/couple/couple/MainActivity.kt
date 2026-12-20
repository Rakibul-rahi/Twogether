package com.couple.couple

import android.content.Context
import android.media.RingtoneManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.telecom.CallAudioState
import android.view.View
import android.view.WindowInsets
import com.hiennv.flutter_callkit_incoming.CallkitConnection
import io.flutter.embedding.android.FlutterFragment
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "couple/keyboard").setMethodCallHandler { call, result ->
            if (call.method == "refresh") {
                result.success(refreshInsets(force = call.arguments == true))
            } else {
                result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "couple/call_audio").setMethodCallHandler { call, result ->
            if (call.method == "route") {
                val callId = call.argument<String>("callId")
                val speaker = call.argument<Boolean>("speaker") == true
                result.success(callId != null && routeCall(callId, speaker))
            } else {
                result.notImplemented()
            }
        }
    }

    // Flutter still leaves room for the keyboard (lib/core/widgets/keyboard_gap.dart). True if the keyboard is in
    // fact hidden; then Flutter gets the insets again. Its own listener can be stuck waiting for the end of a
    // keyboard animation and swallow them: [force] goes past it, straight to the view.
    private fun refreshInsets(force: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return false
        val view = findViewById<View>(FlutterFragment.FLUTTER_VIEW_ID) ?: return false
        val insets = view.rootWindowInsets ?: return false
        if (insets.isVisible(WindowInsets.Type.ime())) return false
        if (force) view.onApplyWindowInsets(insets) else view.requestApplyInsets()
        return true
    }

    // A call is registered with Telecom by flutter_callkit_incoming (a self-managed call), and Telecom then owns
    // where its audio goes: a voice call stays on the earpiece whatever AudioManager is told. The route has to be
    // asked of that call. False if the call isn't registered (then WebRTC's own switch is all there is).
    @Suppress("DEPRECATION") // setAudioRoute / callAudioState: still honoured; their successors need API 34.
    private fun routeCall(callId: String, speaker: Boolean): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        val connection = CallkitConnection.find(callId) ?: return false
        val routes = connection.callAudioState?.supportedRouteMask ?: 0
        val route = when {
            speaker -> CallAudioState.ROUTE_SPEAKER
            routes and CallAudioState.ROUTE_BLUETOOTH != 0 -> CallAudioState.ROUTE_BLUETOOTH
            else -> CallAudioState.ROUTE_WIRED_OR_EARPIECE
        }
        connection.setAudioRoute(route)
        return true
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
