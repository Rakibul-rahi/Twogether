package com.couple.couple

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.io.File

/**
 * Home-screen widget. Shows a picture chosen in the app (the partner's latest doodle, or a photo you
 * pinned) with an optional caption; with no picture it shows the partner's name and the visit countdown.
 * The app writes everything into the widget's shared preferences (see home_widget_sync.dart).
 */
class CoupleWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val kind = widgetData.getString("widget_kind", "") ?: ""
        val picture = loadBitmap(widgetData.getString("widget_image_path", "") ?: "")
        val caption = widgetData.getString("widget_caption", "") ?: ""
        val from = widgetData.getString("widget_from", "") ?: ""

        appWidgetIds.forEach { widgetId ->
            val views = RemoteViews(context.packageName, R.layout.couple_widget).apply {
                setTextViewText(R.id.partner_name, widgetData.getString("partner_name", "Your partner"))
                setTextViewText(R.id.visit_countdown, widgetData.getString("visit_countdown", ""))

                val showPicture = picture != null
                setViewVisibility(R.id.widget_text_state, if (showPicture) View.GONE else View.VISIBLE)
                setViewVisibility(R.id.widget_doodle, if (showPicture && kind == "doodle") View.VISIBLE else View.GONE)
                setViewVisibility(R.id.widget_photo, if (showPicture && kind != "doodle") View.VISIBLE else View.GONE)
                if (picture != null) {
                    if (kind == "doodle") setImageViewBitmap(R.id.widget_doodle, picture)
                    else setImageViewBitmap(R.id.widget_photo, picture)
                }

                val hasText = caption.isNotEmpty() || from.isNotEmpty()
                setViewVisibility(R.id.widget_caption_bar, if (showPicture && hasText) View.VISIBLE else View.GONE)
                setTextViewText(R.id.widget_caption, caption)
                setViewVisibility(R.id.widget_caption, if (caption.isNotEmpty()) View.VISIBLE else View.GONE)
                setTextViewText(R.id.widget_from, if (from.isNotEmpty()) "From $from" else "")
                setViewVisibility(R.id.widget_from, if (from.isNotEmpty()) View.VISIBLE else View.GONE)

                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }

    /** Decodes the picture at a reduced size: a widget update fails if its bitmaps are too big. */
    private fun loadBitmap(path: String): Bitmap? {
        if (path.isEmpty()) return null
        val file = File(path)
        if (!file.exists()) return null
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, bounds)
            var sample = 1
            while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 1000) sample *= 2
            BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
        } catch (_: Exception) {
            null
        } catch (_: OutOfMemoryError) {
            null
        }
    }
}
