#!/usr/bin/env python3
"""Configures generated Android, Windows, and Linux platform folders for RetroTape."""

from pathlib import Path
import re
import struct
import zlib


def make_png(width: int, height: int, rgba_bytes: bytes) -> bytes:
    """Encode raw RGBA bytes into a valid PNG without external dependencies."""
    def chunk(tag: bytes, data: bytes) -> bytes:
        return (
            struct.pack("!I", len(data))
            + tag
            + data
            + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)
        )

    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)
        raw.extend(rgba_bytes[y * stride : (y + 1) * stride])

    ihdr = struct.pack("!IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (
        b"\x89PNG\r\n\x1a\n"
        + chunk(b"IHDR", ihdr)
        + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
        + chunk(b"IEND", b"")
    )


def render_cassette_icon(size: int) -> bytes:
    """Draws a crisp retro cassette launcher icon at the given square resolution."""
    pixels = bytearray(size * size * 4)

    def set_px(x: int, y: int, r: int, g: int, b: int, a: int = 255) -> None:
        if 0 <= x < size and 0 <= y < size:
            idx = (y * size + x) * 4
            pixels[idx] = r
            pixels[idx + 1] = g
            pixels[idx + 2] = b
            pixels[idx + 3] = a

    for y in range(size):
        ny = y / size
        for x in range(size):
            nx = x / size
            dx = max(0.0, abs(nx - 0.5) - 0.36)
            dy = max(0.0, abs(ny - 0.5) - 0.36)
            if dx * dx + dy * dy > 0.14 * 0.14:
                set_px(x, y, 0, 0, 0, 0)
                continue

            r, g, b = 18, 21, 28

            if 0.12 <= nx <= 0.88 and 0.24 <= ny <= 0.76:
                r, g, b = 34, 35, 42
                if 0.17 <= nx <= 0.83 and 0.29 <= ny <= 0.62:
                    if ny <= 0.36:
                        r, g, b = 212, 168, 72
                    else:
                        r, g, b = 24, 24, 28
                if 0.26 <= nx <= 0.74 and 0.42 <= ny <= 0.58:
                    r, g, b = 12, 13, 17
                if 0.26 <= nx <= 0.74 and 0.65 <= ny <= 0.76:
                    r, g, b = 26, 27, 32

                for cx, tape_r in ((0.36, 0.095), (0.64, 0.075)):
                    dist = ((nx - cx) ** 2 + (ny - 0.50) ** 2) ** 0.5
                    if dist <= 0.032:
                        r, g, b = 20, 20, 24
                    elif dist <= 0.055:
                        r, g, b = 242, 198, 92
                    elif dist <= tape_r and 0.42 <= ny <= 0.58:
                        r, g, b = 64, 38, 30

            set_px(x, y, r, g, b, 255)

    return make_png(size, size, bytes(pixels))


DRAWABLE_VECTORS = {
    "ic_stat_cassette.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M4,5C2.9,5 2,5.9 2,7v10c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V7c0,-1.1 -0.9,-2 -2,-2H4zM4,7h16v10h-2.2l-1.2,-2.4C16.3,14.2 15.8,14 15.3,14H8.7c-0.5,0 -1,0.2 -1.3,0.6L6.2,17H4V7zM7.5,9C6.1,9 5,10.1 5,11.5S6.1,14 7.5,14S10,12.9 10,11.5S8.9,9 7.5,9zM7.5,12.4c-0.5,0 -0.9,-0.4 -0.9,-0.9s0.4,-0.9 0.9,-0.9s0.9,0.4 0.9,0.9S8,12.4 7.5,12.4zM16.5,9c-1.4,0 -2.5,1.1 -2.5,2.5s1.1,2.5 2.5,2.5S19,12.9 19,11.5S17.9,9 16.5,9zM16.5,12.4c-0.5,0 -0.9,-0.4 -0.9,-0.9s0.4,-0.9 0.9,-0.9s0.9,0.4 0.9,0.9S17,12.4 16.5,12.4zM10.5,10.8h3v1.4h-3V10.8z" />
</vector>
""",
    "ic_media_prev.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M6,6h2v12H6V6zM9.5,12l8.5,6V6L9.5,12z" />
</vector>
""",
    "ic_media_play.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M8,5v14l11,-7L8,5z" />
</vector>
""",
    "ic_media_pause.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M6,19h4V5H6v14zM14,5v14h4V5h-4z" />
</vector>
""",
    "ic_media_next.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M6,18l8.5,-6L6,6v12zM16,6v12h2V6h-2z" />
</vector>
""",
    "ic_media_stop.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFFFFFFF" android:pathData="M6,6h12v12H6V6z" />
</vector>
""",
    "widget_btn_bg.xml": """<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android"
    android:shape="rectangle">
    <solid android:color="#CC1B2029" />
    <stroke android:width="1dp" android:color="#66FFFFFF" />
    <corners android:radius="8dp" />
</shape>
""",
}


WIDGET_LAYOUT_XML = """<?xml version="1.0" encoding="utf-8"?>
<RelativeLayout xmlns:android="http://schemas.android.com/apk/res/android"
    android:id="@+id/widget_root"
    android:layout_width="match_parent"
    android:layout_height="match_parent"
    android:padding="4dp">

    <ImageView
        android:id="@+id/widget_cassette_bg"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:scaleType="fitXY"
        android:contentDescription="RetroTape Cassette" />

    <!-- Track title & live lyric overlay placed cleanly across the cassette label -->
    <LinearLayout
        android:id="@+id/widget_label_box"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_alignParentTop="true"
        android:layout_marginStart="28dp"
        android:layout_marginEnd="28dp"
        android:layout_marginTop="24dp"
        android:orientation="vertical"
        android:gravity="center_horizontal">

        <TextView
            android:id="@+id/widget_title"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:ellipsize="end"
            android:gravity="center"
            android:maxLines="1"
            android:text="RetroTape"
            android:textColor="#FFF6E7C1"
            android:textSize="13sp"
            android:textStyle="bold"
            android:fontFamily="monospace" />

        <TextView
            android:id="@+id/widget_subtitle"
            android:layout_width="match_parent"
            android:layout_height="wrap_content"
            android:layout_marginTop="1dp"
            android:ellipsize="end"
            android:gravity="center"
            android:maxLines="1"
            android:text="Toca para abrir"
            android:textColor="#FFD9AE52"
            android:textSize="10.5sp"
            android:fontFamily="monospace" />
    </LinearLayout>

    <!-- Physical transport controls seated along the bottom cassette bridge -->
    <LinearLayout
        android:id="@+id/widget_controls"
        android:layout_width="wrap_content"
        android:layout_height="34dp"
        android:layout_alignParentBottom="true"
        android:layout_centerHorizontal="true"
        android:layout_marginBottom="8dp"
        android:gravity="center"
        android:orientation="horizontal">

        <ImageButton
            android:id="@+id/widget_btn_prev"
            android:layout_width="40dp"
            android:layout_height="32dp"
            android:layout_marginEnd="6dp"
            android:background="@drawable/widget_btn_bg"
            android:contentDescription="Anterior"
            android:padding="6dp"
            android:scaleType="fitCenter"
            android:src="@drawable/ic_media_prev" />

        <ImageButton
            android:id="@+id/widget_btn_play_pause"
            android:layout_width="48dp"
            android:layout_height="32dp"
            android:layout_marginEnd="6dp"
            android:background="@drawable/widget_btn_bg"
            android:contentDescription="Reproducir o pausar"
            android:padding="5dp"
            android:scaleType="fitCenter"
            android:src="@drawable/ic_media_play" />

        <ImageButton
            android:id="@+id/widget_btn_next"
            android:layout_width="40dp"
            android:layout_height="32dp"
            android:layout_marginEnd="6dp"
            android:background="@drawable/widget_btn_bg"
            android:contentDescription="Siguiente"
            android:padding="6dp"
            android:scaleType="fitCenter"
            android:src="@drawable/ic_media_next" />

        <ImageButton
            android:id="@+id/widget_btn_stop"
            android:layout_width="40dp"
            android:layout_height="32dp"
            android:background="@drawable/widget_btn_bg"
            android:contentDescription="Detener"
            android:padding="7dp"
            android:scaleType="fitCenter"
            android:src="@drawable/ic_media_stop" />
    </LinearLayout>
</RelativeLayout>
"""


WIDGET_INFO_XML = """<?xml version="1.0" encoding="utf-8"?>
<appwidget-provider xmlns:android="http://schemas.android.com/apk/res/android"
    android:description="@string/retrotape_widget_desc"
    android:initialLayout="@layout/widget_retro_cassette"
    android:minWidth="250dp"
    android:minHeight="130dp"
    android:targetCellWidth="4"
    android:targetCellHeight="2"
    android:resizeMode="horizontal|vertical"
    android:updatePeriodMillis="0"
    android:widgetCategory="home_screen" />
"""


RETRO_WIDGET_PROVIDER_KT = """package com.fleond.retrotape

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Shader
import android.os.Build
import android.widget.RemoteViews
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

class RetroCassetteWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val PREFS_NAME = "retrotape_widget_state"

        fun saveStateAndUpdate(
            context: Context,
            title: String,
            subtitle: String,
            isPlaying: Boolean,
            accentColor: Int,
            shellColor: Int,
            labelBgColor: Int,
            labelTextColor: Int,
            skinName: String,
            progress: Float,
            reelAngle: Float
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
                .putString("title", title)
                .putString("subtitle", subtitle)
                .putBoolean("isPlaying", isPlaying)
                .putInt("accentColor", accentColor)
                .putInt("shellColor", shellColor)
                .putInt("labelBgColor", labelBgColor)
                .putInt("labelTextColor", labelTextColor)
                .putString("skinName", skinName)
                .putFloat("progress", progress)
                .putFloat("reelAngle", reelAngle)
                .apply()

            updateAllWidgets(context)
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, RetroCassetteWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString("title", "RetroTape") ?: "RetroTape"
            val subtitle = prefs.getString("subtitle", "Toca para reproducir") ?: "Toca para reproducir"
            val isPlaying = prefs.getBoolean("isPlaying", false)
            val accentColor = prefs.getInt("accentColor", 0xFFD9AE52.toInt())
            val shellColor = prefs.getInt("shellColor", 0xFF1A1B20.toInt())
            val labelBgColor = prefs.getInt("labelBgColor", 0xFF1E1E22.toInt())
            val labelTextColor = prefs.getInt("labelTextColor", 0xFFF6E7C1.toInt())
            val skinName = prefs.getString("skinName", "MAXELL XLII '86") ?: "MAXELL XLII '86"
            val progress = prefs.getFloat("progress", 0.35f)
            val reelAngle = prefs.getFloat("reelAngle", 0.4f)

            val cassetteBitmap = renderWidgetCassetteBitmap(
                shellColor = shellColor,
                labelBgColor = labelBgColor,
                accentColor = accentColor,
                skinName = skinName,
                progress = progress,
                reelAngle = reelAngle
            )

            val piFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPending = PendingIntent.getActivity(context, 300, openIntent, piFlags)

            fun mediaPending(action: String, code: Int): PendingIntent {
                val intent = Intent(context, RetroCassetteWidgetProvider::class.java).apply {
                    this.action = action
                }
                return PendingIntent.getBroadcast(context, code, intent, piFlags)
            }

            for (appWidgetId in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_retro_cassette)
                views.setImageViewBitmap(R.id.widget_cassette_bg, cassetteBitmap)
                views.setTextViewText(R.id.widget_title, title)
                views.setTextViewText(R.id.widget_subtitle, subtitle)
                views.setTextColor(R.id.widget_title, labelTextColor)
                views.setTextColor(R.id.widget_subtitle, accentColor)
                views.setImageViewResource(
                    R.id.widget_btn_play_pause,
                    if (isPlaying) R.drawable.ic_media_pause else R.drawable.ic_media_play
                )

                views.setOnClickPendingIntent(R.id.widget_cassette_bg, openPending)
                views.setOnClickPendingIntent(R.id.widget_label_box, openPending)
                views.setOnClickPendingIntent(
                    R.id.widget_btn_prev,
                    mediaPending(RetroMediaService.ACTION_PREV, 301)
                )
                views.setOnClickPendingIntent(
                    R.id.widget_btn_play_pause,
                    mediaPending(RetroMediaService.ACTION_PLAY_PAUSE, 302)
                )
                views.setOnClickPendingIntent(
                    R.id.widget_btn_next,
                    mediaPending(RetroMediaService.ACTION_NEXT, 303)
                )
                views.setOnClickPendingIntent(
                    R.id.widget_btn_stop,
                    mediaPending(RetroMediaService.ACTION_STOP, 304)
                )

                manager.updateAppWidget(appWidgetId, views)
            }
        }

        private fun renderWidgetCassetteBitmap(
            shellColor: Int,
            labelBgColor: Int,
            accentColor: Int,
            skinName: String,
            progress: Float,
            reelAngle: Float
        ): Bitmap {
            val w = 520f
            val h = 300f
            val bmp = Bitmap.createBitmap(w.toInt(), h.toInt(), Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)

            // Outer retro cassette shell
            val darkerShell = Color.rgb(
                (Color.red(shellColor) * 0.65f).toInt(),
                (Color.green(shellColor) * 0.65f).toInt(),
                (Color.blue(shellColor) * 0.65f).toInt()
            )
            paint.shader = LinearGradient(
                0f, 0f, w, h,
                shellColor, darkerShell,
                Shader.TileMode.CLAMP
            )
            canvas.drawRoundRect(RectF(4f, 4f, w - 4f, h - 4f), 22f, 22f, paint)
            paint.shader = null

            // Outer metallic bevel border
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 3f
            paint.color = Color.argb(140, 210, 220, 235)
            canvas.drawRoundRect(RectF(5f, 5f, w - 5f, h - 5f), 21f, 21f, paint)
            paint.style = Paint.Style.FILL

            // Cassette sticker label
            val labelRect = RectF(34f, 22f, w - 34f, 210f)
            paint.color = labelBgColor
            canvas.drawRoundRect(labelRect, 12f, 12f, paint)

            // Top colored header band matching active cassette skin
            paint.color = accentColor
            canvas.drawRoundRect(RectF(34f, 22f, w - 34f, 44f), 10f, 10f, paint)
            canvas.drawRect(RectF(34f, 34f, w - 34f, 46f), paint)

            // Skin name silkscreened on top header band
            paint.color = Color.WHITE
            paint.textSize = 14f
            paint.isFakeBoldText = true
            canvas.drawText(skinName.uppercase(), 48f, 39f, paint)

            // Center smoked viewing window cavity
            val winOuter = RectF(92f, 114f, w - 92f, 198f)
            paint.color = Color.rgb(12, 14, 18)
            canvas.drawRoundRect(winOuter, 38f, 38f, paint)

            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 2.5f
            paint.color = Color.argb(120, 180, 190, 205)
            canvas.drawRoundRect(winOuter, 38f, 38f, paint)
            paint.style = Paint.Style.FILL

            // Clip inside window to draw tape spools and spinning hubs
            canvas.save()
            val clipPath = Path().apply {
                addRoundRect(RectF(96f, 118f, w - 96f, 194f), 34f, 34f, Path.Direction.CW)
            }
            canvas.clipPath(clipPath)

            val p = progress.coerceIn(0f, 1f)
            val hubR = 26f
            val minTapeR = 30f
            val maxTapeR = 64f
            val leftR = sqrt(minTapeR * minTapeR + (1f - p) * (maxTapeR * maxTapeR - minTapeR * minTapeR))
            val rightR = sqrt(minTapeR * minTapeR + p * (maxTapeR * maxTapeR - minTapeR * minTapeR))

            val leftCx = 166f
            val rightCx = w - 166f
            val reelCy = 156f

            // Tape packs
            paint.color = Color.rgb(52, 31, 24)
            canvas.drawCircle(leftCx, reelCy, leftR, paint)
            canvas.drawCircle(rightCx, reelCy, rightR, paint)

            // Center window progress ticks & bar
            paint.color = Color.argb(95, 255, 255, 255)
            for (i in 0..6) {
                val tx = 218f + (84f * i / 6f)
                canvas.drawLine(tx, 134f, tx, 144f, paint)
            }
            paint.color = Color.argb(60, 255, 255, 255)
            canvas.drawRoundRect(RectF(216f, 174f, 304f, 180f), 3f, 3f, paint)
            paint.color = accentColor
            canvas.drawRoundRect(RectF(216f, 174f, 216f + 88f * p, 180f), 3f, 3f, paint)

            // Rotating 6-tooth hubs
            drawHub(canvas, leftCx, reelCy, hubR, accentColor, reelAngle)
            drawHub(canvas, rightCx, reelCy, hubR, accentColor, reelAngle * 1.35f)

            canvas.restore()

            // Bottom trapezoid head bridge (behind transport buttons)
            val bridge = Path().apply {
                moveTo(92f, h - 4f)
                lineTo(118f, 224f)
                lineTo(w - 118f, 224f)
                lineTo(w - 92f, h - 4f)
                close()
            }
            paint.color = darkerShell
            canvas.drawPath(bridge, paint)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 2f
            paint.color = Color.argb(90, 200, 210, 225)
            canvas.drawPath(bridge, paint)
            paint.style = Paint.Style.FILL

            // 4 corner Phillips screws
            val screws = listOf(
                Pair(22f, 22f),
                Pair(w - 22f, 22f),
                Pair(22f, h - 22f),
                Pair(w - 22f, h - 22f)
            )
            for ((sx, sy) in screws) {
                paint.color = Color.rgb(170, 178, 190)
                canvas.drawCircle(sx, sy, 7f, paint)
                paint.color = Color.rgb(45, 50, 58)
                paint.strokeWidth = 2f
                canvas.drawLine(sx - 4f, sy - 4f, sx + 4f, sy + 4f, paint)
                canvas.drawLine(sx + 4f, sy - 4f, sx - 4f, sy + 4f, paint)
            }

            return bmp
        }

        private fun drawHub(
            canvas: Canvas,
            cx: Float,
            cy: Float,
            r: Float,
            accentColor: Int,
            angle: Float
        ) {
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            paint.color = Color.rgb(235, 238, 242)
            canvas.drawCircle(cx, cy, r, paint)
            paint.color = Color.rgb(20, 22, 28)
            canvas.drawCircle(cx, cy, r * 0.62f, paint)
            paint.color = Color.rgb(235, 238, 242)
            for (i in 0 until 6) {
                val a = angle + (Math.PI * 2.0 / 6.0 * i).toFloat()
                val tx = cx + cos(a) * r * 0.52f
                val ty = cy + sin(a) * r * 0.52f
                canvas.drawCircle(tx, ty, 3.2f, paint)
            }
            paint.color = accentColor
            val mx = cx + cos(angle) * r * 0.80f
            val my = cy + sin(angle) * r * 0.80f
            canvas.drawCircle(mx, my, 3.0f, paint)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            RetroMediaService.ACTION_PLAY_PAUSE -> handleWidgetAction(context, "togglePlayPause")
            RetroMediaService.ACTION_PREV -> handleWidgetAction(context, "prev")
            RetroMediaService.ACTION_NEXT -> handleWidgetAction(context, "next")
            RetroMediaService.ACTION_STOP -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("stop")
                }
            }
            else -> super.onReceive(context, intent)
        }
    }

    private fun handleWidgetAction(context: Context, action: String) {
        if (RetroMediaBridge.actionListener != null) {
            RetroMediaBridge.dispatch(action)
        } else {
            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            context.startActivity(openIntent)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateAllWidgets(context)
    }
}
"""


RETRO_MEDIA_SERVICE_KT = """package com.fleond.retrotape

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon
import android.media.MediaDescription
import android.media.MediaMetadata
import android.media.browse.MediaBrowser
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.service.media.MediaBrowserService

data class NativeTrackEntry(
    val id: String,
    val title: String,
    val artist: String,
    val album: String,
    val genre: String,
    val isStream: Boolean
)

object RetroMediaBridge {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile var actionListener: ((String, Long?, String?) -> Unit)? = null
    @Volatile var localTracks: List<NativeTrackEntry> = emptyList()
    @Volatile var radioStations: List<NativeTrackEntry> = emptyList()

    fun dispatch(action: String, seekMs: Long? = null, mediaId: String? = null) {
        mainHandler.post {
            actionListener?.invoke(action, seekMs, mediaId)
        }
    }
}

class RetroMediaService : MediaBrowserService() {

    companion object {
        const val CHANNEL_ID = "retrotape_media_playback_channel"
        const val NOTIFICATION_ID = 1084

        const val ACTION_UPDATE = "com.fleond.retrotape.ACTION_UPDATE"
        const val ACTION_STOP_SERVICE = "com.fleond.retrotape.ACTION_STOP_SERVICE"
        const val ACTION_PLAY_PAUSE = "com.fleond.retrotape.ACTION_PLAY_PAUSE"
        const val ACTION_PREV = "com.fleond.retrotape.ACTION_PREV"
        const val ACTION_NEXT = "com.fleond.retrotape.ACTION_NEXT"
        const val ACTION_STOP = "com.fleond.retrotape.ACTION_STOP"

        const val EXTRA_TITLE = "title"
        const val EXTRA_ARTIST = "artist"
        const val EXTRA_ALBUM = "album"
        const val EXTRA_LYRIC_LINE = "lyricLine"
        const val EXTRA_PLAYING = "isPlaying"
        const val EXTRA_BUFFERING = "isBuffering"
        const val EXTRA_POSITION_MS = "positionMs"
        const val EXTRA_DURATION_MS = "durationMs"
        const val EXTRA_IS_STREAM = "isStream"
        const val EXTRA_ACCENT_COLOR = "accentColor"
        const val EXTRA_SHELL_COLOR = "shellColor"
        const val EXTRA_LABEL_BG_COLOR = "labelBgColor"
        const val EXTRA_LABEL_TEXT_COLOR = "labelTextColor"
        const val EXTRA_SKIN_NAME = "skinName"

        private const val ROOT_ID = "retrotape_root"
        private const val FOLDER_LIBRARY = "retrotape_library"
        private const val FOLDER_METAL = "retrotape_metal"
        private const val FOLDER_ROCK = "retrotape_rock"
        private const val FOLDER_RADIOS = "retrotape_radios"
    }

    private lateinit var mediaSession: MediaSession
    private lateinit var notificationManager: NotificationManager

    private var currentTitle: String = "RetroTape"
    private var currentArtist: String = "Stereo Cassette Deck"
    private var currentAlbum: String = "RetroTape"
    private var currentLyricLine: String = ""
    private var currentPlaying: Boolean = false
    private var currentBuffering: Boolean = false
    private var currentPositionMs: Long = 0L
    private var currentDurationMs: Long = 0L
    private var currentIsStream: Boolean = false
    private var currentAccentColor: Int = 0xFFD9AE52.toInt()
    private var currentShellColor: Int = 0xFF1A1B20.toInt()
    private var currentLabelBgColor: Int = 0xFF1E1E22.toInt()
    private var currentLabelTextColor: Int = 0xFFF6E7C1.toInt()
    private var currentSkinName: String = "Maxell XLII '86"
    private var widgetReelAngle: Float = 0.0f
    private var cachedArtColor: Int = 0
    private var cachedArtwork: Bitmap? = null

    override fun onCreate() {
        super.onCreate()
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureNotificationChannel()

        mediaSession = MediaSession(this, "RetroTapeMediaSession").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    RetroMediaBridge.dispatch("play")
                }

                override fun onPause() {
                    RetroMediaBridge.dispatch("pause")
                }

                override fun onStop() {
                    RetroMediaBridge.dispatch("stop")
                }

                override fun onSkipToNext() {
                    RetroMediaBridge.dispatch("next")
                }

                override fun onSkipToPrevious() {
                    RetroMediaBridge.dispatch("prev")
                }

                override fun onSeekTo(pos: Long) {
                    RetroMediaBridge.dispatch("seek", seekMs = pos)
                }

                override fun onPlayFromMediaId(mediaId: String?, extras: Bundle?) {
                    if (!mediaId.isNullOrEmpty()) {
                        RetroMediaBridge.dispatch("playMediaId", mediaId = mediaId)
                    }
                }
            })
            isActive = true
        }
        sessionToken = mediaSession.sessionToken
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_UPDATE -> {
                currentTitle = intent.getStringExtra(EXTRA_TITLE) ?: currentTitle
                currentArtist = intent.getStringExtra(EXTRA_ARTIST) ?: currentArtist
                currentAlbum = intent.getStringExtra(EXTRA_ALBUM) ?: currentAlbum
                currentLyricLine = intent.getStringExtra(EXTRA_LYRIC_LINE) ?: ""
                currentPlaying = intent.getBooleanExtra(EXTRA_PLAYING, false)
                currentBuffering = intent.getBooleanExtra(EXTRA_BUFFERING, false)
                currentPositionMs = intent.getLongExtra(EXTRA_POSITION_MS, 0L)
                currentDurationMs = intent.getLongExtra(EXTRA_DURATION_MS, 0L)
                currentIsStream = intent.getBooleanExtra(EXTRA_IS_STREAM, false)
                currentAccentColor = intent.getIntExtra(EXTRA_ACCENT_COLOR, currentAccentColor)
                currentShellColor = intent.getIntExtra(EXTRA_SHELL_COLOR, currentShellColor)
                currentLabelBgColor = intent.getIntExtra(EXTRA_LABEL_BG_COLOR, currentLabelBgColor)
                currentLabelTextColor = intent.getIntExtra(EXTRA_LABEL_TEXT_COLOR, currentLabelTextColor)
                currentSkinName = intent.getStringExtra(EXTRA_SKIN_NAME) ?: currentSkinName

                if (currentPlaying) {
                    widgetReelAngle = (widgetReelAngle + 0.55f) % 6.283f
                }

                updateMediaSessionAndNotification()
                syncHomeScreenWidget()
            }
            ACTION_PLAY_PAUSE -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("togglePlayPause")
                } else {
                    launchMainApp()
                }
            }
            ACTION_PREV -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("prev")
                } else {
                    launchMainApp()
                }
            }
            ACTION_NEXT -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("next")
                } else {
                    launchMainApp()
                }
            }
            ACTION_STOP -> RetroMediaBridge.dispatch("stop")
            ACTION_STOP_SERVICE -> {
                currentPlaying = false
                currentBuffering = false
                currentLyricLine = ""
                updateStoppedState()
                syncHomeScreenWidget()
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun launchMainApp() {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        startActivity(openIntent)
    }

    private fun syncHomeScreenWidget() {
        val displaySubtitle = if (currentLyricLine.isNotEmpty()) {
            "♪ $currentLyricLine"
        } else {
            currentArtist
        }
        val progress = if (currentIsStream || currentDurationMs <= 0L) {
            0.45f
        } else {
            (currentPositionMs.toFloat() / currentDurationMs.toFloat()).coerceIn(0f, 1f)
        }
        RetroCassetteWidgetProvider.saveStateAndUpdate(
            context = this,
            title = currentTitle,
            subtitle = displaySubtitle,
            isPlaying = currentPlaying,
            accentColor = currentAccentColor,
            shellColor = currentShellColor,
            labelBgColor = currentLabelBgColor,
            labelTextColor = currentLabelTextColor,
            skinName = currentSkinName,
            progress = progress,
            reelAngle = widgetReelAngle
        )
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Reproducción RetroTape",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Controles de música y letras en vivo en notificaciones y pantalla bloqueada"
                setShowBadge(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            notificationManager.createNotificationChannel(channel)
        }
    }

    private fun getArtworkBitmap(accentColor: Int): Bitmap {
        if (cachedArtwork != null && cachedArtColor == accentColor) {
            return cachedArtwork!!
        }
        val size = 256
        val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bmp)
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)

        paint.shader = LinearGradient(
            0f, 0f, size.toFloat(), size.toFloat(),
            Color.rgb(24, 28, 38), Color.rgb(10, 12, 18),
            Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, size.toFloat(), size.toFloat(), paint)
        paint.shader = null

        paint.color = Color.rgb(34, 37, 46)
        canvas.drawRoundRect(RectF(22f, 58f, 234f, 198f), 14f, 14f, paint)

        paint.color = Color.rgb(22, 24, 30)
        canvas.drawRoundRect(RectF(36f, 70f, 220f, 162f), 8f, 8f, paint)

        paint.color = accentColor
        canvas.drawRoundRect(RectF(36f, 70f, 220f, 88f), 6f, 6f, paint)

        paint.color = Color.rgb(10, 12, 16)
        canvas.drawRoundRect(RectF(56f, 106f, 200f, 150f), 14f, 14f, paint)

        paint.color = Color.rgb(54, 32, 24)
        canvas.drawCircle(92f, 128f, 22f, paint)
        canvas.drawCircle(164f, 128f, 18f, paint)

        paint.color = accentColor
        canvas.drawCircle(92f, 128f, 12f, paint)
        canvas.drawCircle(164f, 128f, 12f, paint)

        paint.color = Color.rgb(16, 18, 22)
        canvas.drawCircle(92f, 128f, 6f, paint)
        canvas.drawCircle(164f, 128f, 6f, paint)

        paint.color = Color.rgb(24, 26, 33)
        canvas.drawRoundRect(RectF(62f, 172f, 194f, 198f), 6f, 6f, paint)

        cachedArtColor = accentColor
        cachedArtwork = bmp
        return bmp
    }

    private fun updateMediaSessionAndNotification() {
        val artwork = getArtworkBitmap(currentAccentColor)
        val durationForMetadata = if (currentIsStream || currentDurationMs <= 0L) -1L else currentDurationMs

        // When synced lyrics are active, display the live lyric line directly on Lock Screen & Notification!
        val displayedArtist = if (currentLyricLine.isNotEmpty()) {
            "♪ $currentLyricLine"
        } else {
            currentArtist
        }
        val displayedAlbum = if (currentLyricLine.isNotEmpty()) {
            currentArtist.ifEmpty { currentAlbum }
        } else {
            currentAlbum
        }

        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, displayedArtist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, displayedAlbum)
            .putLong(MediaMetadata.METADATA_KEY_DURATION, durationForMetadata)
            .putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, artwork)
            .putBitmap(MediaMetadata.METADATA_KEY_ART, artwork)
            .build()
        mediaSession.setMetadata(metadata)

        val pbStateCode = when {
            currentBuffering -> PlaybackState.STATE_BUFFERING
            currentPlaying -> PlaybackState.STATE_PLAYING
            else -> PlaybackState.STATE_PAUSED
        }

        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_SKIP_TO_NEXT or
            (if (!currentIsStream) PlaybackState.ACTION_SEEK_TO else 0L)

        val playbackState = PlaybackState.Builder()
            .setActions(actions)
            .setState(
                pbStateCode,
                currentPositionMs,
                if (currentPlaying) 1.0f else 0.0f
            )
            .build()
        mediaSession.setPlaybackState(playbackState)
        mediaSession.isActive = true

        val notification = buildMediaNotification(artwork, displayedArtist, displayedAlbum)

        if (currentPlaying || currentBuffering) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(
                    NOTIFICATION_ID,
                    notification,
                    ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                )
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } else {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_DETACH)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(false)
            }
            notificationManager.notify(NOTIFICATION_ID, notification)
        }
    }

    private fun updateStoppedState() {
        val playbackState = PlaybackState.Builder()
            .setActions(PlaybackState.ACTION_PLAY)
            .setState(PlaybackState.STATE_STOPPED, 0L, 0.0f)
            .build()
        mediaSession.setPlaybackState(playbackState)
        mediaSession.isActive = false

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        notificationManager.cancel(NOTIFICATION_ID)
    }

    private fun buildMediaNotification(
        artwork: Bitmap,
        contentText: String,
        subText: String
    ): Notification {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

        val openAppIntent = Intent(this, MainActivity::class.java).apply {
            this.flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val contentPendingIntent = PendingIntent.getActivity(this, 100, openAppIntent, flags)

        fun serviceActionIntent(action: String, reqCode: Int): PendingIntent {
            val i = Intent(this, RetroMediaService::class.java).apply { this.action = action }
            return PendingIntent.getService(this, reqCode, i, flags)
        }

        fun makeAction(iconRes: Int, label: String, pi: PendingIntent): Notification.Action {
            return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                Notification.Action.Builder(
                    Icon.createWithResource(this, iconRes),
                    label,
                    pi
                ).build()
            } else {
                @Suppress("DEPRECATION")
                Notification.Action.Builder(iconRes, label, pi).build()
            }
        }

        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }

        val mediaStyle = Notification.MediaStyle()
            .setMediaSession(mediaSession.sessionToken)
            .setShowActionsInCompactView(0, 1, 2)

        return builder
            .setSmallIcon(R.drawable.ic_stat_cassette)
            .setLargeIcon(artwork)
            .setContentTitle(currentTitle)
            .setContentText(contentText)
            .setSubText(subText)
            .setContentIntent(contentPendingIntent)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(currentPlaying || currentBuffering)
            .setOnlyAlertOnce(true)
            .setCategory(Notification.CATEGORY_TRANSPORT)
            .addAction(
                makeAction(
                    R.drawable.ic_media_prev,
                    "Anterior",
                    serviceActionIntent(ACTION_PREV, 101)
                )
            )
            .addAction(
                makeAction(
                    if (currentPlaying) R.drawable.ic_media_pause else R.drawable.ic_media_play,
                    if (currentPlaying) "Pausar" else "Reproducir",
                    serviceActionIntent(ACTION_PLAY_PAUSE, 102)
                )
            )
            .addAction(
                makeAction(
                    R.drawable.ic_media_next,
                    "Siguiente",
                    serviceActionIntent(ACTION_NEXT, 103)
                )
            )
            .addAction(
                makeAction(
                    R.drawable.ic_media_stop,
                    "Detener",
                    serviceActionIntent(ACTION_STOP, 104)
                )
            )
            .setStyle(mediaStyle)
            .build()
    }

    // ---- Android Auto MediaBrowserService ----

    override fun onGetRoot(
        clientPackageName: String,
        clientUid: Int,
        rootHints: Bundle?
    ): BrowserRoot {
        return BrowserRoot(ROOT_ID, null)
    }

    override fun onLoadChildren(
        parentId: String,
        result: Result<MutableList<MediaBrowser.MediaItem>>
    ) {
        val items = mutableListOf<MediaBrowser.MediaItem>()

        fun folderItem(id: String, title: String): MediaBrowser.MediaItem {
            val desc = MediaDescription.Builder()
                .setMediaId(id)
                .setTitle(title)
                .build()
            return MediaBrowser.MediaItem(desc, MediaBrowser.MediaItem.FLAG_BROWSABLE)
        }

        fun playableItem(entry: NativeTrackEntry): MediaBrowser.MediaItem {
            val desc = MediaDescription.Builder()
                .setMediaId(entry.id)
                .setTitle(entry.title)
                .setSubtitle(entry.artist.ifEmpty { entry.album })
                .build()
            return MediaBrowser.MediaItem(desc, MediaBrowser.MediaItem.FLAG_PLAYABLE)
        }

        when (parentId) {
            ROOT_ID -> {
                items.add(folderItem(FOLDER_LIBRARY, "Biblioteca Local"))
                items.add(folderItem(FOLDER_METAL, "Radios Metal"))
                items.add(folderItem(FOLDER_ROCK, "Radios Rock"))
                items.add(folderItem(FOLDER_RADIOS, "Todas las Emisoras"))
            }
            FOLDER_LIBRARY -> {
                RetroMediaBridge.localTracks.take(150).forEach { items.add(playableItem(it)) }
            }
            FOLDER_METAL -> {
                RetroMediaBridge.radioStations
                    .filter { it.genre.equals("Metal", ignoreCase = true) }
                    .forEach { items.add(playableItem(it)) }
            }
            FOLDER_ROCK -> {
                RetroMediaBridge.radioStations
                    .filter { it.genre.equals("Rock", ignoreCase = true) }
                    .forEach { items.add(playableItem(it)) }
            }
            FOLDER_RADIOS -> {
                RetroMediaBridge.radioStations.forEach { items.add(playableItem(it)) }
            }
        }
        result.sendResult(items)
    }

    override fun onDestroy() {
        mediaSession.isActive = false
        mediaSession.release()
        super.onDestroy()
    }
}
"""


MAIN_ACTIVITY_KT = """package com.fleond.retrotape

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val permChannelName = "com.fleond.retrotape/permissions"
    private val mediaChannelName = "com.fleond.retrotape/media"
    private val audioPermRequestCode = 4084
    private val notifPermRequestCode = 4085
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingNotifResult: MethodChannel.Result? = null
    private var mediaChannel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, permChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestAudioPermission" -> handleAudioPermission(result)
                    "requestNotificationPermission" -> handleNotificationPermission(result)
                    "hasAllFilesAccess" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            result.success(Environment.isExternalStorageManager())
                        } else {
                            result.success(true)
                        }
                    }
                    "requestAllFilesAccess" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                            if (Environment.isExternalStorageManager()) {
                                result.success(true)
                            } else {
                                try {
                                    val intent = Intent(
                                        Settings.ACTION_MANAGE_APP_ALL_FILES_ACCESS_PERMISSION,
                                        Uri.parse("package:$packageName")
                                    )
                                    startActivity(intent)
                                    result.success(true)
                                } catch (_: Exception) {
                                    try {
                                        startActivity(Intent(Settings.ACTION_MANAGE_ALL_FILES_ACCESS_PERMISSION))
                                        result.success(true)
                                    } catch (_: Exception) {
                                        result.success(false)
                                    }
                                }
                            }
                        } else {
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        val mChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannelName)
        mediaChannel = mChannel

        RetroMediaBridge.actionListener = { action, seekMs, mediaId ->
            val args = HashMap<String, Any?>()
            args["action"] = action
            if (seekMs != null) args["seekMs"] = seekMs
            if (mediaId != null) args["mediaId"] = mediaId
            mChannel.invokeMethod("onMediaAction", args)
        }

        mChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "updatePlayback" -> {
                    try {
                        val intent = Intent(this, RetroMediaService::class.java).apply {
                            action = RetroMediaService.ACTION_UPDATE
                            putExtra(RetroMediaService.EXTRA_TITLE, call.argument<String>("title") ?: "RetroTape")
                            putExtra(RetroMediaService.EXTRA_ARTIST, call.argument<String>("artist") ?: "")
                            putExtra(RetroMediaService.EXTRA_ALBUM, call.argument<String>("album") ?: "RetroTape")
                            putExtra(RetroMediaService.EXTRA_LYRIC_LINE, call.argument<String>("lyricLine") ?: "")
                            putExtra(RetroMediaService.EXTRA_PLAYING, call.argument<Boolean>("isPlaying") ?: false)
                            putExtra(RetroMediaService.EXTRA_BUFFERING, call.argument<Boolean>("isBuffering") ?: false)
                            putExtra(RetroMediaService.EXTRA_POSITION_MS, (call.argument<Number>("positionMs")?.toLong()) ?: 0L)
                            putExtra(RetroMediaService.EXTRA_DURATION_MS, (call.argument<Number>("durationMs")?.toLong()) ?: 0L)
                            putExtra(RetroMediaService.EXTRA_IS_STREAM, call.argument<Boolean>("isStream") ?: false)
                            putExtra(RetroMediaService.EXTRA_ACCENT_COLOR, (call.argument<Number>("accentColor")?.toInt()) ?: 0xFFD9AE52.toInt())
                            putExtra(RetroMediaService.EXTRA_SHELL_COLOR, (call.argument<Number>("shellColor")?.toInt()) ?: 0xFF1A1B20.toInt())
                            putExtra(RetroMediaService.EXTRA_LABEL_BG_COLOR, (call.argument<Number>("labelBgColor")?.toInt()) ?: 0xFF1E1E22.toInt())
                            putExtra(RetroMediaService.EXTRA_LABEL_TEXT_COLOR, (call.argument<Number>("labelTextColor")?.toInt()) ?: 0xFFF6E7C1.toInt())
                            putExtra(RetroMediaService.EXTRA_SKIN_NAME, call.argument<String>("skinName") ?: "Maxell XLII '86")
                        }
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                        val isBuffering = call.argument<Boolean>("isBuffering") ?: false
                        if (isPlaying || isBuffering) {
                            ContextCompat.startForegroundService(this, intent)
                        } else {
                            startService(intent)
                        }
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("MEDIA_SERVICE_ERROR", e.message, null)
                    }
                }
                "stopPlayback" -> {
                    try {
                        val intent = Intent(this, RetroMediaService::class.java).apply {
                            action = RetroMediaService.ACTION_STOP_SERVICE
                        }
                        startService(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "requestPinWidget" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val mgr = AppWidgetManager.getInstance(this)
                        if (mgr.isRequestPinAppWidgetSupported) {
                            val provider = ComponentName(this, RetroCassetteWidgetProvider::class.java)
                            val requested = mgr.requestPinAppWidget(provider, null, null)
                            result.success(requested)
                        } else {
                            result.success(false)
                        }
                    } else {
                        result.success(false)
                    }
                }
                "syncCatalog" -> {
                    @Suppress("UNCHECKED_CAST")
                    val localsRaw = call.argument<List<Map<String, Any?>>>("localTracks") ?: emptyList()
                    @Suppress("UNCHECKED_CAST")
                    val radiosRaw = call.argument<List<Map<String, Any?>>>("radioStations") ?: emptyList()

                    fun mapEntries(raw: List<Map<String, Any?>>): List<NativeTrackEntry> =
                        raw.map {
                            NativeTrackEntry(
                                id = (it["id"] as? String) ?: "",
                                title = (it["title"] as? String) ?: "",
                                artist = (it["artist"] as? String) ?: "",
                                album = (it["album"] as? String) ?: "",
                                genre = (it["genre"] as? String) ?: "",
                                isStream = (it["isStream"] as? Boolean) ?: false
                            )
                        }

                    RetroMediaBridge.localTracks = mapEntries(localsRaw)
                    RetroMediaBridge.radioStations = mapEntries(radiosRaw)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun handleAudioPermission(result: MethodChannel.Result) {
        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        if (ContextCompat.checkSelfPermission(this, perm) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingAudioResult = result
        ActivityCompat.requestPermissions(this, arrayOf(perm), audioPermRequestCode)
    }

    private fun handleNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val perm = Manifest.permission.POST_NOTIFICATIONS
        if (ContextCompat.checkSelfPermission(this, perm) == PackageManager.PERMISSION_GRANTED) {
            result.success(true)
            return
        }
        pendingNotifResult = result
        ActivityCompat.requestPermissions(this, arrayOf(perm), notifPermRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (requestCode == audioPermRequestCode) {
            pendingAudioResult?.success(granted)
            pendingAudioResult = null
        } else if (requestCode == notifPermRequestCode) {
            pendingNotifResult?.success(granted)
            pendingNotifResult = null
        }
    }
}
"""

AUTOMOTIVE_APP_DESC_XML = """<?xml version="1.0" encoding="utf-8"?>
<automotiveApp>
    <uses name="media" />
</automotiveApp>
"""

ANDROID_NATIVE_MEDIA_COMPONENTS = """
        <meta-data
            android:name="com.google.android.gms.car.application"
            android:resource="@xml/automotive_app_desc" />

        <service
            android:name=".RetroMediaService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
        </service>

        <receiver
            android:name=".RetroCassetteWidgetProvider"
            android:exported="true"
            android:label="RetroTape Cassette">
            <intent-filter>
                <action android:name="android.appwidget.action.APPWIDGET_UPDATE" />
            </intent-filter>
            <meta-data
                android:name="android.appwidget.provider"
                android:resource="@xml/retro_cassette_widget_info" />
        </receiver>
"""


def configure_android_gradle_signing() -> None:
    """Patches android/app/build.gradle.kts (or build.gradle) to sign releases using android/key.properties."""
    kts_path = Path("android/app/build.gradle.kts")
    if kts_path.exists():
        text = kts_path.read_text(encoding="utf-8")
        if "keystorePropertiesFile" not in text:
            header = (
                "import java.util.Properties\n"
                "import java.io.FileInputStream\n\n"
            )
            props_loader = (
                "val keystoreProperties = Properties()\n"
                'val keystorePropertiesFile = rootProject.file("key.properties")\n'
                "if (keystorePropertiesFile.exists()) {\n"
                "    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n"
                "}\n\n"
            )
            text = header + text
            text = text.replace("android {", props_loader + "android {", 1)

            signing_block = """    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {"""
            text = text.replace("    buildTypes {", signing_block, 1)
            text = text.replace(
                'signingConfig = signingConfigs.getByName("debug")',
                'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")',
            )
            kts_path.write_text(text, encoding="utf-8")
            print("Configured persistent release signing in android/app/build.gradle.kts")
        return

    groovy_path = Path("android/app/build.gradle")
    if groovy_path.exists():
        text = groovy_path.read_text(encoding="utf-8")
        if "keystorePropertiesFile" not in text:
            props_loader = (
                "def keystoreProperties = new Properties()\n"
                "def keystorePropertiesFile = rootProject.file('key.properties')\n"
                "if (keystorePropertiesFile.exists()) {\n"
                "    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))\n"
                "}\n\n"
            )
            text = text.replace("android {", props_loader + "android {", 1)
            signing_block = """    signingConfigs {
        release {
            if (keystorePropertiesFile.exists()) {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile file(keystoreProperties['storeFile'])
                storePassword keystoreProperties['storePassword']
            }
        }
    }

    buildTypes {"""
            text = text.replace("    buildTypes {", signing_block, 1)
            text = text.replace(
                "signingConfig = signingConfigs.debug",
                "signingConfig = keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug",
            )
            text = text.replace(
                "signingConfig signingConfigs.debug",
                "signingConfig keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug",
            )
            groovy_path.write_text(text, encoding="utf-8")
            print("Configured persistent release signing in android/app/build.gradle")


def configure_android() -> None:
    manifest_path = Path("android/app/src/main/AndroidManifest.xml")
    if manifest_path.exists():
        text = manifest_path.read_text(encoding="utf-8")

        permissions = [
            '    <uses-permission android:name="android.permission.INTERNET" />',
            '    <uses-permission android:name="android.permission.WAKE_LOCK" />',
            '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />',
            '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />',
            '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />',
            '    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />',
            '    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />',
            '    <uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" />',
        ]
        missing = [p for p in permissions if p.strip() not in text]
        if missing:
            text = re.sub(
                r"(<manifest[^>]*>\s*)",
                r"\1" + "\n".join(missing) + "\n",
                text,
                count=1,
            )

        text = re.sub(
            r'android:label="[^"]*"',
            'android:label="RetroTape"',
            text,
            count=1,
        )
        if "android:usesCleartextTraffic" not in text:
            text = text.replace(
                "<application",
                '<application\n        android:usesCleartextTraffic="true"\n        android:requestLegacyExternalStorage="true"',
                1,
            )

        if ".RetroMediaService" not in text:
            text = text.replace(
                "</application>",
                ANDROID_NATIVE_MEDIA_COMPONENTS + "\n    </application>",
                1,
            )

        manifest_path.write_text(text, encoding="utf-8")
        print("Configured AndroidManifest.xml with RetroMediaService & RetroCassetteWidgetProvider")

    xml_dir = Path("android/app/src/main/res/xml")
    xml_dir.mkdir(parents=True, exist_ok=True)
    (xml_dir / "automotive_app_desc.xml").write_text(
        AUTOMOTIVE_APP_DESC_XML,
        encoding="utf-8",
    )
    (xml_dir / "retro_cassette_widget_info.xml").write_text(
        WIDGET_INFO_XML,
        encoding="utf-8",
    )
    print("Created automotive_app_desc.xml and retro_cassette_widget_info.xml")

    layout_dir = Path("android/app/src/main/res/layout")
    layout_dir.mkdir(parents=True, exist_ok=True)
    (layout_dir / "widget_retro_cassette.xml").write_text(
        WIDGET_LAYOUT_XML,
        encoding="utf-8",
    )
    print("Created layout/widget_retro_cassette.xml")

    values_dir = Path("android/app/src/main/res/values")
    values_dir.mkdir(parents=True, exist_ok=True)
    (values_dir / "retrotape_strings.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources>\n'
        '    <string name="retrotape_widget_desc">Widget cassette retro para controlar tu música desde la pantalla de inicio</string>\n'
        '</resources>\n',
        encoding="utf-8",
    )

    drawable_dir = Path("android/app/src/main/res/drawable")
    drawable_dir.mkdir(parents=True, exist_ok=True)
    for name, xml in DRAWABLE_VECTORS.items():
        (drawable_dir / name).write_text(xml, encoding="utf-8")
    print(f"Created {len(DRAWABLE_VECTORS)} monochrome media vector drawables")

    raw_dir = Path("android/app/src/main/res/raw")
    raw_dir.mkdir(parents=True, exist_ok=True)
    (raw_dir / "keep.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources xmlns:tools="http://schemas.android.com/tools"\n'
        '    tools:keep="@drawable/ic_stat_cassette,@drawable/ic_media_prev,@drawable/ic_media_play,@drawable/ic_media_pause,@drawable/ic_media_next,@drawable/ic_media_stop,@drawable/widget_btn_bg,@layout/widget_retro_cassette,@xml/retro_cassette_widget_info,@xml/automotive_app_desc" />\n',
        encoding="utf-8",
    )

    configure_android_gradle_signing()

    kt_candidates = list(Path("android/app/src/main/kotlin").rglob("MainActivity.kt"))
    if kt_candidates:
        kt_dir = kt_candidates[0].parent
        (kt_dir / "MainActivity.kt").write_text(MAIN_ACTIVITY_KT, encoding="utf-8")
        (kt_dir / "RetroMediaService.kt").write_text(
            RETRO_MEDIA_SERVICE_KT,
            encoding="utf-8",
        )
        (kt_dir / "RetroCassetteWidgetProvider.kt").write_text(
            RETRO_WIDGET_PROVIDER_KT,
            encoding="utf-8",
        )
        print(f"Configured MainActivity.kt, RetroMediaService.kt and RetroCassetteWidgetProvider.kt in {kt_dir}")

    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    res_root = Path("android/app/src/main/res")
    if res_root.exists():
        for folder, px in densities.items():
            target_dir = res_root / folder
            target_dir.mkdir(parents=True, exist_ok=True)
            (target_dir / "ic_launcher.png").write_bytes(render_cassette_icon(px))
        print("Generated retro cassette launcher icons for Android")


def configure_windows() -> None:
    main_cpp = Path("windows/runner/main.cpp")
    if main_cpp.exists():
        text = main_cpp.read_text(encoding="utf-8")
        text = text.replace('L"retrotape"', 'L"RetroTape"')
        main_cpp.write_text(text, encoding="utf-8")
        print("Configured Windows runner title")


def configure_linux() -> None:
    my_app = Path("linux/my_application.cc")
    if my_app.exists():
        text = my_app.read_text(encoding="utf-8")
        text = text.replace('"retrotape"', '"RetroTape"')
        my_app.write_text(text, encoding="utf-8")
        print("Configured Linux runner title")


if __name__ == "__main__":
    configure_android()
    configure_windows()
    configure_linux()
