package com.couple.couple

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import com.google.firebase.messaging.RemoteMessage
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingService
import java.io.File
import java.net.HttpURLConnection
import java.net.URL

/**
 * Handles the "doodle" push natively, so the home-screen widget updates and the notification shows
 * even when the app is closed (Dart code can't run for a notification-style push). The Worker sends
 * doodles as data-only messages on Android. Every other message is left to the Firebase plugin.
 */
class DoodleMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        val data = message.data
        if (data["type"] != "doodle") return
        val imageUrl = data["imageUrl"].orEmpty()
        val caption = data["caption"].orEmpty()
        val from = data["fromName"].orEmpty()
        try {
            updateWidget(imageUrl, caption, from)
        } catch (_: Exception) {
            // The notification below still tells them; the app re-syncs the widget when opened.
        }
        showNotification(data["title"].orEmpty(), data["body"].orEmpty())
    }

    private fun updateWidget(imageUrl: String, caption: String, from: String) {
        val path = download(resized(imageUrl)) ?: download(imageUrl) ?: return
        // Same preferences file home_widget writes to and CoupleWidgetProvider reads.
        getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE).edit()
            .putString("widget_kind", "doodle")
            .putString("widget_image_path", path)
            .putString("widget_caption", caption)
            .putString("widget_from", from)
            .commit()
        val manager = AppWidgetManager.getInstance(this)
        val ids = manager.getAppWidgetIds(ComponentName(this, CoupleWidgetProvider::class.java))
        if (ids.isEmpty()) return
        sendBroadcast(
            Intent(AppWidgetManager.ACTION_APPWIDGET_UPDATE).apply {
                component = ComponentName(this@DoodleMessagingService, CoupleWidgetProvider::class.java)
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            },
        )
    }

    /** Same resize the app asks Cloudinary for (see cloudinaryFit in cloudinary_url.dart). */
    private fun resized(url: String): String {
        val marker = "/image/upload/"
        val i = url.indexOf(marker)
        if (i < 0 || !url.contains("res.cloudinary.com")) return url
        return url.substring(0, i + marker.length) + "c_limit,w_900,q_auto,f_auto/" + url.substring(i + marker.length)
    }

    private fun download(url: String): String? {
        if (!url.startsWith("https://")) return null
        return try {
            val conn = (URL(url).openConnection() as HttpURLConnection).apply {
                connectTimeout = 10_000
                readTimeout = 15_000
            }
            if (conn.responseCode != 200) return null
            val bytes = conn.inputStream.use { it.readBytes() }
            if (bytes.isEmpty()) return null
            val file = File(cacheDir, "widget_image_n${System.currentTimeMillis()}")
            file.writeBytes(bytes)
            cacheDir.listFiles()?.forEach {
                if (it.name.startsWith("widget_image_") && it.path != file.path) it.delete()
            }
            file.path
        } catch (_: Exception) {
            null
        }
    }

    private fun showNotification(title: String, body: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Doodles", NotificationManager.IMPORTANCE_HIGH),
            )
        }
        val open = PendingIntent.getActivity(
            this,
            0,
            // A link into the app: Flutter turns it into a route (here Memories > Doodles), also when the app is
            // already running. It targets our own activity, so no intent filter (and no public link) is needed.
            Intent(Intent.ACTION_VIEW, Uri.parse("twogether://app/memories/doodles"))
                .setClass(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(open)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()
        manager.notify(DOODLE_NOTIFICATION_ID, notification)
    }

    private companion object {
        const val CHANNEL = "doodles"
        const val DOODLE_NOTIFICATION_ID = 7001
    }
}
