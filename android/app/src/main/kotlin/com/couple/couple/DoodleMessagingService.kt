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
 * Handles the "doodle" push, and the "moment" push of a photo, natively, so the home-screen widget updates
 * and the notification shows even when the app is closed (Dart code can't run for a notification-style
 * push). The Worker sends these as data-only messages on Android, with the picture already signed; a moment
 * push without a picture (a video) is a normal notification and is left to the Firebase plugin, like every
 * other message.
 */
class DoodleMessagingService : FlutterFirebaseMessagingService() {
    override fun onMessageReceived(message: RemoteMessage) {
        super.onMessageReceived(message)
        val data = message.data
        val kind = when {
            data["type"] == "doodle" -> Kind.DOODLE
            data["type"] == "moment" && data.containsKey("imageUrl") -> Kind.MOMENT
            else -> return
        }
        val imageUrl = data["imageUrl"].orEmpty()
        val caption = data["caption"].orEmpty()
        val from = data["fromName"].orEmpty()
        try {
            updateWidget(kind, imageUrl, caption, from)
        } catch (_: Exception) {
            // The notification below still tells them; the app re-syncs the widget when opened.
        }
        showNotification(kind, data["title"].orEmpty(), data["body"].orEmpty())
    }

    /** What arrived: its widget kind (as the app writes it), channel, notification id and where a tap leads. */
    private enum class Kind(
        val widgetKind: String,
        val channel: String,
        val channelName: String,
        val notificationId: Int,
        val link: String,
    ) {
        DOODLE("doodle", "doodles", "Doodles", 7001, "twogether://app/memories/doodles"),
        MOMENT("moment", "moments", "Moments", 7002, "twogether://app/moments"),
    }

    private fun updateWidget(kind: Kind, imageUrl: String, caption: String, from: String) {
        // Already signed and widget-sized by the Worker (media is private: only signed URLs load).
        val path = download(imageUrl) ?: return
        // Same preferences file home_widget writes to and CoupleWidgetProvider reads.
        getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE).edit()
            .putString("widget_kind", kind.widgetKind)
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

    private fun showNotification(kind: Kind, title: String, body: String) {
        val manager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(kind.channel, kind.channelName, NotificationManager.IMPORTANCE_HIGH),
            )
        }
        val open = PendingIntent.getActivity(
            this,
            kind.notificationId,
            // A link into the app: Flutter turns it into a route (Memories > Doodles, or Moments), also when the
            // app is already running. It targets our own activity, so no intent filter (and no public link) is needed.
            Intent(Intent.ACTION_VIEW, Uri.parse(kind.link))
                .setClass(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val notification = NotificationCompat.Builder(this, kind.channel)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(open)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build()
        manager.notify(kind.notificationId, notification)
    }
}
