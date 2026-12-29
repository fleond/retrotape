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
    "ic_media_shuffle_on.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#FFF5B942" android:pathData="M10.59,9.17L5.41,4 4,5.41l5.17,5.17 1.42,-1.41zM14.5,4l2.04,2.04L4,18.59 5.41,20 17.96,7.46 20,9.5V4h-5.5zm0.33,9.41l-1.41,1.41 3.13,3.13L14.5,20H20v-5.5l-2.04,2.04 -3.13,-3.13z" />
    <path android:fillColor="#FFF5B942" android:pathData="M12,21.5m-1.5,0a1.5,1.5 0,1 1,3 0a1.5,1.5 0,1 1,-3 0" />
</vector>
""",
    "ic_media_shuffle_off.xml": """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path android:fillColor="#B3FFFFFF" android:pathData="M10.59,9.17L5.41,4 4,5.41l5.17,5.17 1.42,-1.41zM14.5,4l2.04,2.04L4,18.59 5.41,20 17.96,7.46 20,9.5V4h-5.5zm0.33,9.41l-1.41,1.41 3.13,3.13L14.5,20H20v-5.5l-2.04,2.04 -3.13,-3.13z" />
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

    <!-- Outer retro cassette shell (360x210 ARGB_8888, cached in RAM) -->
    <ImageView
        android:id="@+id/widget_cassette_bg"
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:scaleType="fitXY"
        android:contentDescription="RetroTape Cassette" />

    <!-- Exact proportional window overlay (matches 520x300 cassette geometry at any widget size) -->
    <LinearLayout
        android:layout_width="match_parent"
        android:layout_height="match_parent"
        android:orientation="vertical"
        android:weightSum="300">

        <FrameLayout
            android:layout_width="match_parent"
            android:layout_height="0dp"
            android:layout_weight="118" />

        <LinearLayout
            android:layout_width="match_parent"
            android:layout_height="0dp"
            android:layout_weight="76"
            android:orientation="horizontal"
            android:weightSum="520">

            <FrameLayout
                android:layout_width="0dp"
                android:layout_height="match_parent"
                android:layout_weight="96" />

            <!-- Center viewing window: static frame when paused, 6-frame ViewFlipper when playing -->
            <FrameLayout
                android:id="@+id/widget_window_slot"
                android:layout_width="0dp"
                android:layout_height="match_parent"
                android:layout_weight="328">

                <ImageView
                    android:id="@+id/widget_reels_static"
                    android:layout_width="match_parent"
                    android:layout_height="match_parent"
                    android:scaleType="fitXY"
                    android:contentDescription="Carretes en pausa" />

                <ViewFlipper
                    android:id="@+id/widget_reels_flipper"
                    android:layout_width="match_parent"
                    android:layout_height="match_parent"
                    android:autoStart="true"
                    android:flipInterval="120"
                    android:visibility="gone">

                    <ImageView
                        android:id="@+id/widget_reel_frame_0"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 1" />

                    <ImageView
                        android:id="@+id/widget_reel_frame_1"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 2" />

                    <ImageView
                        android:id="@+id/widget_reel_frame_2"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 3" />

                    <ImageView
                        android:id="@+id/widget_reel_frame_3"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 4" />

                    <ImageView
                        android:id="@+id/widget_reel_frame_4"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 5" />

                    <ImageView
                        android:id="@+id/widget_reel_frame_5"
                        android:layout_width="match_parent"
                        android:layout_height="match_parent"
                        android:scaleType="fitXY"
                        android:contentDescription="Cinta girando 6" />
                </ViewFlipper>
            </FrameLayout>

            <FrameLayout
                android:layout_width="0dp"
                android:layout_height="match_parent"
                android:layout_weight="96" />
        </LinearLayout>

        <FrameLayout
            android:layout_width="match_parent"
            android:layout_height="0dp"
            android:layout_weight="106" />
    </LinearLayout>

    <!-- Track title & live lyric overlay placed cleanly across the cassette label -->
    <LinearLayout
        android:id="@+id/widget_label_box"
        android:layout_width="match_parent"
        android:layout_height="wrap_content"
        android:layout_alignParentTop="true"
        android:layout_marginStart="28dp"
        android:layout_marginEnd="28dp"
        android:layout_marginTop="22dp"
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
import android.os.PowerManager
import android.view.View
import android.widget.RemoteViews
import kotlin.math.cos
import kotlin.math.sin
import kotlin.math.sqrt

class RetroCassetteWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val PREFS_NAME = "retrotape_widget_state"

        private var cachedShellKey: String = ""
        private var cachedShellBitmap: Bitmap? = null

        private var cachedFramesKey: String = ""
        private var cachedReelFrames: Array<Bitmap>? = null
        private var lastWidgetSignature: String = ""
        private var lastWidgetUpdateMs: Long = 0L

        private val FRAME_VIEW_IDS = intArrayOf(
            R.id.widget_reel_frame_0,
            R.id.widget_reel_frame_1,
            R.id.widget_reel_frame_2,
            R.id.widget_reel_frame_3,
            R.id.widget_reel_frame_4,
            R.id.widget_reel_frame_5
        )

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
            force: Boolean = false
        ) {
            // Zero work & zero disk writes if the user has no cassette widget pinned!
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, RetroCassetteWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return

            val progressBucket = (progress.coerceIn(0f, 1f) * 20f).toInt().coerceIn(0, 20)
            val sig = "$title|$subtitle|$isPlaying|$accentColor|$shellColor|$labelBgColor|$labelTextColor|$skinName|$progressBucket"
            val nowMs = System.currentTimeMillis()

            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val prevPlaying = prefs.getBoolean("isPlaying", false)
            val prevTitle = prefs.getString("title", "") ?: ""
            val stateChanged = (isPlaying != prevPlaying) || (title != prevTitle)

            // Save battery: if screen is completely off and play-state did not change,
            // skip disk writes and Binder IPC until screen turns on!
            val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
            if (!force && pm != null && !pm.isInteractive && !stateChanged) {
                return
            }

            if (!force && sig == lastWidgetSignature) {
                return
            }

            // Throttle lyric-only / progress-only widget bitmap pushes to >= 4s
            if (!force && !stateChanged && (nowMs - lastWidgetUpdateMs) < 4000L) {
                return
            }

            lastWidgetSignature = sig
            lastWidgetUpdateMs = nowMs

            prefs.edit()
                .putString("title", title)
                .putString("subtitle", subtitle)
                .putBoolean("isPlaying", isPlaying)
                .putInt("accentColor", accentColor)
                .putInt("shellColor", shellColor)
                .putInt("labelBgColor", labelBgColor)
                .putInt("labelTextColor", labelTextColor)
                .putString("skinName", skinName)
                .putFloat("progress", progress)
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
            val progress = prefs.getFloat("progress", 0.35f).coerceIn(0f, 1f)

            val shellBitmap = getOrRenderShellBitmap(
                shellColor = shellColor,
                labelBgColor = labelBgColor,
                accentColor = accentColor,
                skinName = skinName
            )
            val reelFrames = getOrRenderReelFrames(
                accentColor = accentColor,
                progress = progress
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
                views.setImageViewBitmap(R.id.widget_cassette_bg, shellBitmap)
                views.setTextViewText(R.id.widget_title, title)
                views.setTextViewText(R.id.widget_subtitle, subtitle)
                views.setTextColor(R.id.widget_title, labelTextColor)
                views.setTextColor(R.id.widget_subtitle, accentColor)
                views.setImageViewResource(
                    R.id.widget_btn_play_pause,
                    if (isPlaying) R.drawable.ic_media_pause else R.drawable.ic_media_play
                )

                // Zero-CPU native launcher tape reel animation using ViewFlipper when playing!
                if (isPlaying) {
                    views.setViewVisibility(R.id.widget_reels_static, View.GONE)
                    views.setViewVisibility(R.id.widget_reels_flipper, View.VISIBLE)
                    for (i in FRAME_VIEW_IDS.indices) {
                        views.setImageViewBitmap(FRAME_VIEW_IDS[i], reelFrames[i])
                    }
                } else {
                    views.setViewVisibility(R.id.widget_reels_flipper, View.GONE)
                    views.setViewVisibility(R.id.widget_reels_static, View.VISIBLE)
                    views.setImageViewBitmap(R.id.widget_reels_static, reelFrames[0])
                }

                views.setOnClickPendingIntent(R.id.widget_cassette_bg, openPending)
                views.setOnClickPendingIntent(R.id.widget_label_box, openPending)
                views.setOnClickPendingIntent(R.id.widget_window_slot, openPending)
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

        private fun getOrRenderShellBitmap(
            shellColor: Int,
            labelBgColor: Int,
            accentColor: Int,
            skinName: String
        ): Bitmap {
            val key = "$shellColor|$labelBgColor|$accentColor|$skinName"
            val existing = cachedShellBitmap
            if (existing != null && cachedShellKey == key) {
                return existing
            }
            val bmp = renderShellBitmap(shellColor, labelBgColor, accentColor, skinName)
            cachedShellKey = key
            cachedShellBitmap = bmp
            return bmp
        }

        private fun getOrRenderReelFrames(
            accentColor: Int,
            progress: Float
        ): Array<Bitmap> {
            // Quantize progress to 5% buckets so lyric updates reuse cached frames in <0.2ms
            val bucket = (progress * 20f).toInt().coerceIn(0, 20)
            val key = "$accentColor|$bucket"
            val existing = cachedReelFrames
            if (existing != null && cachedFramesKey == key) {
                return existing
            }
            val quantizedProgress = bucket / 20f
            val frames = Array(6) { idx ->
                renderReelWindowFrame(
                    accentColor = accentColor,
                    progress = quantizedProgress,
                    frameIndex = idx
                )
            }
            cachedFramesKey = key
            cachedReelFrames = frames
            return frames
        }

        private fun renderShellBitmap(
            shellColor: Int,
            labelBgColor: Int,
            accentColor: Int,
            skinName: String
        ): Bitmap {
            // 360x210 ARGB_8888 (~302 KB) scaled from logical 520x300 cassette geometry
            val outW = 360
            val outH = 210
            val w = 520f
            val h = 300f
            val bmp = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bmp)
            canvas.scale(outW / w, outH / h)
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
            paint.color = Color.argb(145, 210, 220, 235)
            canvas.drawRoundRect(RectF(5f, 5f, w - 5f, h - 5f), 21f, 21f, paint)
            paint.style = Paint.Style.FILL

            // Cassette sticker label
            val labelRect = RectF(34f, 20f, w - 34f, 210f)
            paint.color = labelBgColor
            canvas.drawRoundRect(labelRect, 12f, 12f, paint)

            // Top colored header band matching active cassette skin
            paint.color = accentColor
            canvas.drawRoundRect(RectF(34f, 20f, w - 34f, 42f), 10f, 10f, paint)
            canvas.drawRect(RectF(34f, 32f, w - 34f, 44f), paint)

            // Skin name silkscreened on top header band
            paint.color = Color.WHITE
            paint.textSize = 14f
            paint.isFakeBoldText = true
            canvas.drawText(skinName.uppercase(), 48f, 37f, paint)

            // Recessed viewing window bezel (window interior is drawn by ViewFlipper overlay at x=96..424, y=118..194)
            val winOuter = RectF(90f, 112f, w - 90f, 200f)
            paint.color = Color.rgb(12, 14, 18)
            canvas.drawRoundRect(winOuter, 16f, 16f, paint)

            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 2.5f
            paint.color = Color.argb(130, 185, 195, 210)
            canvas.drawRoundRect(winOuter, 16f, 16f, paint)
            paint.style = Paint.Style.FILL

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

        private fun renderReelWindowFrame(
            accentColor: Int,
            progress: Float,
            frameIndex: Int
        ): Bitmap {
            // 220x52 RGB_565 = only 22.8 KB per frame (137 KB total for all 6 smooth frames!)
            val outW = 220
            val outH = 52
            val w = 328f
            val h = 76f
            val bmp = Bitmap.createBitmap(outW, outH, Bitmap.Config.RGB_565)
            val canvas = Canvas(bmp)
            canvas.scale(outW / w, outH / h)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)

            // Smoked glass interior background
            canvas.drawColor(Color.rgb(11, 13, 18))

            val p = progress.coerceIn(0f, 1f)
            val hubR = 25f
            val minTapeR = 29f
            val maxTapeR = 62f
            val leftR = sqrt(minTapeR * minTapeR + (1f - p) * (maxTapeR * maxTapeR - minTapeR * minTapeR))
            val rightR = sqrt(minTapeR * minTapeR + p * (maxTapeR * maxTapeR - minTapeR * minTapeR))

            val leftCx = 70f
            val rightCx = w - 70f
            val reelCy = h * 0.5f

            // Magnetic tape packs + concentric winding rings
            paint.color = Color.rgb(54, 32, 24)
            canvas.drawCircle(leftCx, reelCy, leftR, paint)
            canvas.drawCircle(rightCx, reelCy, rightR, paint)

            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 1.1f
            paint.color = Color.argb(32, 255, 235, 215)
            var r = hubR + 5f
            while (r < leftR - 2f) {
                canvas.drawCircle(leftCx, reelCy, r, paint)
                r += 6f
            }
            r = hubR + 5f
            while (r < rightR - 2f) {
                canvas.drawCircle(rightCx, reelCy, r, paint)
                r += 6f
            }
            paint.style = Paint.Style.FILL

            // Moving magnetic tape strip traveling left -> right across center window
            paint.color = Color.rgb(42, 24, 18)
            canvas.drawRect(RectF(112f, reelCy - 9f, 216f, reelCy + 9f), paint)
            paint.color = Color.argb(85, 220, 185, 145)
            val shift = (frameIndex / 6f) * 18f
            var tx = 114f + shift
            while (tx < 214f) {
                canvas.drawRect(RectF(tx, reelCy - 7f, tx + 4f, reelCy + 7f), paint)
                tx += 18f
            }

            // Center window calibration ticks & live progress bar
            paint.color = Color.argb(105, 255, 255, 255)
            paint.strokeWidth = 1.4f
            for (i in 0..6) {
                val tickX = 122f + (84f * i / 6f)
                canvas.drawLine(tickX, 12f, tickX, 22f, paint)
            }
            paint.color = Color.argb(65, 255, 255, 255)
            canvas.drawRoundRect(RectF(120f, 56f, 208f, 62f), 3f, 3f, paint)
            paint.color = accentColor
            canvas.drawRoundRect(RectF(120f, 56f, 120f + 88f * p, 62f), 3f, 3f, paint)

            // 6-tooth hubs step by 10 degrees per frame (60 degrees = seamless infinite 360° spin!)
            val stepRad = ((Math.PI / 3.0) * (frameIndex / 6.0)).toFloat()
            drawHub(canvas, leftCx, reelCy, hubR, accentColor, stepRad)
            drawHub(canvas, rightCx, reelCy, hubR, accentColor, stepRad)

            // Subtle diagonal acrylic glass sheen
            val glare = Path().apply {
                moveTo(58f, 0f)
                lineTo(96f, 0f)
                lineTo(74f, h)
                lineTo(42f, h)
                close()
            }
            paint.color = Color.argb(20, 255, 255, 255)
            canvas.drawPath(glare, paint)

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
                val tx = cx + cos(a) * r * 0.50f
                val ty = cy + sin(a) * r * 0.50f
                canvas.drawCircle(tx, ty, 3.2f, paint)
            }
            // Three symmetrical accent markers every 120° so 60°/120° spin looks ultra smooth
            paint.color = accentColor
            for (i in 0 until 3) {
                val a = angle + (Math.PI * 2.0 / 3.0 * i).toFloat()
                val mx = cx + cos(a) * r * 0.78f
                val my = cy + sin(a) * r * 0.78f
                canvas.drawCircle(mx, my, 2.8f, paint)
            }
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
                } else {
                    val stopIntent = Intent(context, RetroMediaService::class.java).apply {
                        action = RetroMediaService.ACTION_STOP_SERVICE
                    }
                    try {
                        context.startService(stopIntent)
                    } catch (_: Exception) {}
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
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.drawable.Icon
import java.io.File
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaDescription
import android.media.MediaMetadata
import android.media.MediaPlayer
import android.media.browse.MediaBrowser
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.service.media.MediaBrowserService
import org.json.JSONArray
import org.json.JSONObject

object RetroAudioFocusManager {
    private var audioManager: AudioManager? = null
    private var focusRequest: AudioFocusRequest? = null
    @Volatile var hasFocus: Boolean = false
    @Volatile var resumeOnFocusGain: Boolean = false

    private val listener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_LOSS -> {
                // Another music app (Spotify, YouTube Music, Car Radio) took focus:
                // pause RetroTape immediately and abandon focus so two apps never overlap.
                hasFocus = false
                resumeOnFocusGain = false
                abandonFocus()
                val svc = RetroMediaBridge.activeService
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("pause")
                } else {
                    svc?.pauseFromExternalFocusLoss()
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                // Phone call or Google Assistant voice prompt: pause and auto-resume after.
                hasFocus = false
                val svc = RetroMediaBridge.activeService
                val wasPlaying = svc?.isCurrentlyPlaying() == true
                if (wasPlaying) {
                    resumeOnFocusGain = true
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("pause")
                    } else {
                        svc?.pauseFromExternalFocusLoss()
                    }
                }
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                // Google Maps / Waze navigation prompt in Android Auto: duck volume politely.
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("duck")
                } else {
                    RetroMediaBridge.activeService?.setFallbackDucked(true)
                }
            }
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasFocus = true
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("unduck")
                    if (resumeOnFocusGain) {
                        resumeOnFocusGain = false
                        RetroMediaBridge.dispatch("play")
                    }
                } else {
                    val svc = RetroMediaBridge.activeService
                    svc?.setFallbackDucked(false)
                    if (resumeOnFocusGain) {
                        resumeOnFocusGain = false
                        svc?.resumeFromExternalFocusGain()
                    }
                }
            }
        }
    }

    /**
     * Always asserts AUDIOFOCUS_GAIN so any currently playing app (Spotify, YouTube Music, etc.)
     * on the phone or Android Auto receives AUDIOFOCUS_LOSS and pauses cleanly.
     */
    fun requestFocus(context: Context): Boolean {
        val am = (context.applicationContext.getSystemService(Context.AUDIO_SERVICE) as? AudioManager)
            ?: return true
        audioManager = am
        resumeOnFocusGain = false

        val res = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = focusRequest ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                .setAcceptsDelayedFocusGain(true)
                .setWillPauseWhenDucked(false)
                .setOnAudioFocusChangeListener(listener, Handler(Looper.getMainLooper()))
                .build()
                .also { focusRequest = it }
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                listener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN
            )
        }
        hasFocus = (res == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
        return hasFocus
    }

    fun ensureFocus(context: Context) {
        if (!hasFocus) {
            requestFocus(context)
        }
    }

    fun abandonFocus() {
        val am = audioManager ?: return
        hasFocus = false
        resumeOnFocusGain = false
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus(listener)
            }
        } catch (_: Exception) {}
    }
}

data class NativeTrackEntry(
    val id: String,
    val title: String,
    val artist: String,
    val album: String,
    val genre: String,
    val uri: String,
    val coverArtPath: String = "",
    val isStream: Boolean
)

data class NativeMixtapeEntry(
    val id: String,
    val name: String,
    val sideAIds: List<String>,
    val sideBIds: List<String>
)

object RetroMediaBridge {
    private const val AUTO_CATALOG_PREFS = "retrotape_auto_catalog"
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"

    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile var actionListener: ((String, Long?, String?) -> Unit)? = null
    @Volatile var activeService: RetroMediaService? = null
    @Volatile var isServiceInForeground: Boolean = false
    @Volatile var localTracks: List<NativeTrackEntry> = emptyList()
    @Volatile var radioStations: List<NativeTrackEntry> = emptyList()
    @Volatile var favoriteIds: Set<String> = emptySet()
    @Volatile var mixtapes: List<NativeMixtapeEntry> = emptyList()

    fun dispatch(action: String, seekMs: Long? = null, mediaId: String? = null) {
        mainHandler.post {
            actionListener?.invoke(action, seekMs, mediaId)
        }
    }

    fun saveCatalog(
        context: Context,
        locals: List<NativeTrackEntry>,
        radios: List<NativeTrackEntry>,
        favorites: Set<String> = favoriteIds,
        mixtapeList: List<NativeMixtapeEntry> = mixtapes
    ) {
        localTracks = locals
        radioStations = radios
        favoriteIds = favorites
        mixtapes = mixtapeList
        try {
            fun toJson(list: List<NativeTrackEntry>): String {
                val arr = JSONArray()
                for (item in list.take(1000)) {
                    val obj = JSONObject()
                    obj.put("id", item.id)
                    obj.put("title", item.title)
                    obj.put("artist", item.artist)
                    obj.put("album", item.album)
                    obj.put("genre", item.genre)
                    obj.put("uri", item.uri)
                    obj.put("coverArtPath", item.coverArtPath)
                    obj.put("isStream", item.isStream)
                    arr.put(obj)
                }
                return arr.toString()
            }

            val favArr = JSONArray()
            for (fid in favorites) favArr.put(fid)

            val mixArr = JSONArray()
            for (m in mixtapeList) {
                val obj = JSONObject()
                obj.put("id", m.id)
                obj.put("name", m.name)
                val aArr = JSONArray()
                for (id in m.sideAIds) aArr.put(id)
                val bArr = JSONArray()
                for (id in m.sideBIds) bArr.put(id)
                obj.put("sideATrackIds", aArr)
                obj.put("sideBTrackIds", bArr)
                mixArr.put(obj)
            }

            context.getSharedPreferences(AUTO_CATALOG_PREFS, Context.MODE_PRIVATE).edit()
                .putString("localTracksJson", toJson(locals))
                .putString("radioStationsJson", toJson(radios))
                .putString("favoriteIdsJson", favArr.toString())
                .putString("mixtapesJson", mixArr.toString())
                .apply()
        } catch (_: Exception) {}

        activeService?.notifyCatalogChanged()
    }

    /**
     * Loads the persisted local library & radio stations directly from disk when
     * Android Auto cold-starts RetroMediaService before Flutter/MainActivity opens.
     */
    fun ensureCatalogLoaded(context: Context) {
        if (localTracks.isEmpty()) {
            val fromFlutter = parseAudioJson(
                context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                    .getString("flutter.retrotape_local_tracks_v1", null),
                defaultIsStream = false
            )
            if (fromFlutter.isNotEmpty()) {
                localTracks = fromFlutter
            } else {
                val fromAuto = parseAudioJson(
                    context.getSharedPreferences(AUTO_CATALOG_PREFS, Context.MODE_PRIVATE)
                        .getString("localTracksJson", null),
                    defaultIsStream = false
                )
                if (fromAuto.isNotEmpty()) {
                    localTracks = fromAuto
                }
            }
        }

        if (radioStations.isEmpty()) {
            val fromFlutter = parseAudioJson(
                context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                    .getString("flutter.retrotape_radio_stations_v1", null),
                defaultIsStream = true
            )
            if (fromFlutter.isNotEmpty()) {
                radioStations = fromFlutter
            } else {
                val fromAuto = parseAudioJson(
                    context.getSharedPreferences(AUTO_CATALOG_PREFS, Context.MODE_PRIVATE)
                        .getString("radioStationsJson", null),
                    defaultIsStream = true
                )
                if (fromAuto.isNotEmpty()) {
                    radioStations = fromAuto
                }
            }
        }

        if (favoriteIds.isEmpty()) {
            try {
                val rawFav = context.getSharedPreferences(AUTO_CATALOG_PREFS, Context.MODE_PRIVATE)
                    .getString("favoriteIdsJson", null)
                if (!rawFav.isNullOrBlank()) {
                    val arr = JSONArray(rawFav)
                    val set = LinkedHashSet<String>()
                    for (i in 0 until arr.length()) {
                        val id = arr.optString(i, "").trim()
                        if (id.isNotEmpty()) set.add(id)
                    }
                    favoriteIds = set
                }
            } catch (_: Exception) {}
        }

        if (mixtapes.isEmpty()) {
            val fromFlutter = parseMixtapesJson(
                context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                    .getString("flutter.retrotape_mixtapes_v1", null)
            )
            if (fromFlutter.isNotEmpty()) {
                mixtapes = fromFlutter
            } else {
                val fromAuto = parseMixtapesJson(
                    context.getSharedPreferences(AUTO_CATALOG_PREFS, Context.MODE_PRIVATE)
                        .getString("mixtapesJson", null)
                )
                if (fromAuto.isNotEmpty()) {
                    mixtapes = fromAuto
                }
            }
        }
    }

    private fun parseMixtapesJson(raw: String?): List<NativeMixtapeEntry> {
        if (raw.isNullOrBlank()) return emptyList()
        return try {
            val arr = JSONArray(raw)
            val list = ArrayList<NativeMixtapeEntry>(arr.length())
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "").trim()
                val name = obj.optString("name", "Mixtape").trim()
                if (id.isEmpty()) continue
                fun idsOf(key: String): List<String> {
                    val a = obj.optJSONArray(key) ?: return emptyList()
                    val out = ArrayList<String>(a.length())
                    for (j in 0 until a.length()) {
                        val s = a.optString(j, "").trim()
                        if (s.isNotEmpty()) out.add(s)
                    }
                    return out
                }
                list.add(NativeMixtapeEntry(id, name, idsOf("sideATrackIds"), idsOf("sideBTrackIds")))
            }
            list
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun saveLastTrack(context: Context, id: String, uri: String) {
        try {
            context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE).edit()
                .putString("flutter.retrotape_last_track_id_v1", id)
                .putString("flutter.retrotape_last_track_uri_v1", uri)
                .apply()
        } catch (_: Exception) {}
    }

    fun findLastPlayedTrack(context: Context): NativeTrackEntry? {
        ensureCatalogLoaded(context)
        val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
        val lastId = prefs.getString("flutter.retrotape_last_track_id_v1", null)
        val lastUri = prefs.getString("flutter.retrotape_last_track_uri_v1", null)
        val all = localTracks + radioStations
        if (!lastId.isNullOrEmpty()) {
            all.firstOrNull { it.id == lastId }?.let { return it }
        }
        if (!lastUri.isNullOrEmpty()) {
            all.firstOrNull { it.uri == lastUri }?.let { return it }
        }
        return null
    }

    fun loadLastPositionMs(context: Context): Long {
        return try {
            val prefs = context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
            prefs.getLong("flutter.retrotape_last_position_ms_v1", 0L).coerceAtLeast(0L)
        } catch (_: Exception) {
            0L
        }
    }

    fun loadShuffleEnabled(context: Context): Boolean {
        return try {
            context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                .getBoolean("flutter.retrotape_shuffle_v1", false)
        } catch (_: Exception) {
            false
        }
    }

    fun saveShuffleEnabled(context: Context, enabled: Boolean) {
        try {
            context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE).edit()
                .putBoolean("flutter.retrotape_shuffle_v1", enabled)
                .apply()
        } catch (_: Exception) {}
    }

    private fun parseAudioJson(raw: String?, defaultIsStream: Boolean): List<NativeTrackEntry> {
        if (raw.isNullOrBlank()) return emptyList()
        return try {
            val arr = JSONArray(raw)
            val result = ArrayList<NativeTrackEntry>(arr.length())
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "").trim()
                val title = obj.optString("title", "").trim()
                val uri = obj.optString("uri", "").trim()
                if (id.isEmpty() || title.isEmpty()) continue
                val artist = obj.optString("artist", "").trim()
                val subtitle = obj.optString("subtitle", "").trim()
                val folder = obj.optString("folder", "").trim()
                val album = obj.optString("album", "").trim().ifEmpty {
                    if (defaultIsStream) subtitle else folder
                }
                val genre = obj.optString("genre", "General").trim()
                val coverArtPath = obj.optString("coverArtPath", "").trim()
                val isStream = obj.optBoolean("isStream", defaultIsStream)
                result.add(
                    NativeTrackEntry(
                        id = id,
                        title = title,
                        artist = artist.ifEmpty { subtitle },
                        album = album,
                        genre = genre,
                        uri = uri,
                        coverArtPath = coverArtPath,
                        isStream = isStream
                    )
                )
            }
            result
        } catch (_: Exception) {
            emptyList()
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
        const val EXTRA_COVER_ART_PATH = "coverArtPath"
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
        const val EXTRA_SHUFFLE = "shuffleEnabled"

        const val CUSTOM_ACTION_TOGGLE_SHUFFLE = "com.fleond.retrotape.CUSTOM_TOGGLE_SHUFFLE"
        const val MEDIA_ID_SHUFFLE_ALL = "__retrotape_shuffle_all__"
        const val MEDIA_ID_SHUFFLE_FAVORITES = "__retrotape_shuffle_favorites__"

        private const val ROOT_ID = "retrotape_root"
        private const val FOLDER_FAVORITES = "retrotape_favorites"
        private const val FOLDER_MIXTAPES = "retrotape_mixtapes"
        private const val MIXTAPE_PREFIX = "retrotape_mixtape::"
        private const val FOLDER_LIBRARY = "retrotape_library"
        private const val FOLDER_ALBUMS = "retrotape_albums"
        private const val ALBUM_PREFIX = "retrotape_album::"
        private const val FOLDER_METAL = "retrotape_metal"
        private const val FOLDER_ROCK = "retrotape_rock"
        private const val FOLDER_RADIOS = "retrotape_radios"
    }

    private lateinit var mediaSession: MediaSession
    private lateinit var notificationManager: NotificationManager

    private var currentTitle: String = "RetroTape"
    private var currentArtist: String = "Stereo Cassette Deck"
    private var currentAlbum: String = "RetroTape"
    private var currentCoverArtPath: String = ""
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
    private var currentShuffle: Boolean = false
    private val shuffleRng = java.util.Random()

    private var isInForeground: Boolean = false
    private var lastNotificationSignature: String = ""
    private var lastMetadataSignature: String = ""
    private var lastCoreTrackSignature: String = ""
    private var lastPlaybackSignature: String = ""
    private var cachedArtKey: String = ""
    private var cachedArtwork: Bitmap? = null

    // Power-safe WakeLock & WifiLock held ONLY while audio is actively playing/buffering
    private var playbackWakeLock: PowerManager.WakeLock? = null
    private var streamWifiLock: WifiManager.WifiLock? = null

    // Lightweight native MediaPlayer fallback for Android Auto cold-start playback
    // when the phone is locked and Flutter/MainActivity is not running yet.
    private var fallbackPlayer: MediaPlayer? = null
    private var fallbackTrack: NativeTrackEntry? = null

    private val screenOnReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == Intent.ACTION_SCREEN_ON && (currentPlaying || currentBuffering)) {
                updateMediaSessionAndNotification(forceNotify = true)
                syncHomeScreenWidget(force = true)
            }
        }
    }

    private fun isScreenInteractive(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager ?: return true
        return pm.isInteractive
    }

    private fun updateWakeLocks(active: Boolean, isStream: Boolean) {
        try {
            if (active) {
                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                if (pm != null) {
                    val wl = playbackWakeLock ?: pm.newWakeLock(
                        PowerManager.PARTIAL_WAKE_LOCK,
                        "RetroTape:PlaybackWakeLock"
                    ).apply {
                        setReferenceCounted(false)
                        playbackWakeLock = this
                    }
                    // Safe 2-hour timeout refreshed per track so it can never leak permanently
                    wl.acquire(2L * 60L * 60L * 1000L)
                }
                if (isStream) {
                    val wm = applicationContext.getSystemService(Context.WIFI_SERVICE) as? WifiManager
                    if (wm != null) {
                        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            WifiManager.WIFI_MODE_FULL_LOW_LATENCY
                        } else {
                            @Suppress("DEPRECATION")
                            WifiManager.WIFI_MODE_FULL_HIGH_PERF
                        }
                        val wfl = streamWifiLock ?: wm.createWifiLock(mode, "RetroTape:StreamWifiLock").apply {
                            setReferenceCounted(false)
                            streamWifiLock = this
                        }
                        if (!wfl.isHeld) wfl.acquire()
                    }
                } else {
                    if (streamWifiLock?.isHeld == true) streamWifiLock?.release()
                }
            } else {
                if (playbackWakeLock?.isHeld == true) playbackWakeLock?.release()
                if (streamWifiLock?.isHeld == true) streamWifiLock?.release()
            }
        } catch (_: Exception) {}
    }

    private val becomingNoisyReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY) {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("pause")
                } else {
                    pauseFallback()
                }
            }
        }
    }

    fun isCurrentlyPlaying(): Boolean = currentPlaying

    fun pauseFromExternalFocusLoss() {
        pauseFallback()
    }

    fun resumeFromExternalFocusGain() {
        resumeOrStartFallback()
    }

    fun setFallbackDucked(ducked: Boolean) {
        val vol = if (ducked) 0.25f else 1.0f
        try {
            fallbackPlayer?.setVolume(vol, vol)
        } catch (_: Exception) {}
    }

    override fun onCreate() {
        super.onCreate()
        RetroMediaBridge.activeService = this
        RetroMediaBridge.ensureCatalogLoaded(this)
        currentShuffle = RetroMediaBridge.loadShuffleEnabled(this)
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        ensureNotificationChannel()

        val noisyFilter = IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
        val screenFilter = IntentFilter(Intent.ACTION_SCREEN_ON)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(becomingNoisyReceiver, noisyFilter, Context.RECEIVER_NOT_EXPORTED)
            registerReceiver(screenOnReceiver, screenFilter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(becomingNoisyReceiver, noisyFilter)
            registerReceiver(screenOnReceiver, screenFilter)
        }

        mediaSession = MediaSession(this, "RetroTapeMediaSession").apply {
            setCallback(object : MediaSession.Callback() {
                override fun onPlay() {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("play")
                    } else {
                        resumeOrStartFallback()
                    }
                }

                override fun onPause() {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("pause")
                    } else {
                        pauseFallback()
                    }
                }

                override fun onStop() {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("stop")
                    } else {
                        stopFallbackAndService()
                    }
                }

                override fun onSkipToNext() {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("next")
                    } else {
                        skipFallback(1)
                    }
                }

                override fun onSkipToPrevious() {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("prev")
                    } else {
                        skipFallback(-1)
                    }
                }

                override fun onSeekTo(pos: Long) {
                    if (RetroMediaBridge.actionListener != null) {
                        RetroMediaBridge.dispatch("seek", seekMs = pos)
                    } else {
                        try {
                            fallbackPlayer?.seekTo(pos.toInt())
                            currentPositionMs = pos
                            updateMediaSessionAndNotification(forceNotify = false)
                        } catch (_: Exception) {}
                    }
                }

                override fun onPlayFromMediaId(mediaId: String?, extras: Bundle?) {
                    if (mediaId.isNullOrEmpty()) return
                    if (RetroMediaBridge.actionListener != null) {
                        releaseFallbackPlayer()
                        RetroMediaBridge.dispatch("playMediaId", mediaId = mediaId)
                    } else {
                        playFallbackByMediaId(mediaId)
                    }
                }

                override fun onCustomAction(action: String, extras: Bundle?) {
                    if (action == CUSTOM_ACTION_TOGGLE_SHUFFLE) {
                        if (RetroMediaBridge.actionListener != null) {
                            RetroMediaBridge.dispatch("toggleShuffle")
                        } else {
                            currentShuffle = !currentShuffle
                            RetroMediaBridge.saveShuffleEnabled(this@RetroMediaService, currentShuffle)
                            updateMediaSessionAndNotification(forceNotify = false)
                        }
                    }
                }
            })
            isActive = true
        }
        sessionToken = mediaSession.sessionToken
    }

    fun notifyCatalogChanged() {
        try {
            notifyChildrenChanged(ROOT_ID)
            notifyChildrenChanged(FOLDER_FAVORITES)
            notifyChildrenChanged(FOLDER_MIXTAPES)
            notifyChildrenChanged(FOLDER_LIBRARY)
            notifyChildrenChanged(FOLDER_ALBUMS)
            notifyChildrenChanged(FOLDER_METAL)
            notifyChildrenChanged(FOLDER_ROCK)
            notifyChildrenChanged(FOLDER_RADIOS)
        } catch (_: Exception) {}
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_UPDATE -> {
                // Flutter took over playback — release any cold-start Android Auto fallback player
                releaseFallbackPlayer()

                currentTitle = intent.getStringExtra(EXTRA_TITLE) ?: currentTitle
                currentArtist = intent.getStringExtra(EXTRA_ARTIST) ?: currentArtist
                currentAlbum = intent.getStringExtra(EXTRA_ALBUM) ?: currentAlbum
                currentCoverArtPath = intent.getStringExtra(EXTRA_COVER_ART_PATH) ?: ""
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
                currentShuffle = intent.getBooleanExtra(EXTRA_SHUFFLE, currentShuffle)

                if (currentPlaying || currentBuffering) {
                    RetroAudioFocusManager.ensureFocus(this)
                }
                updateWakeLocks(active = currentPlaying || currentBuffering, isStream = currentIsStream)

                updateMediaSessionAndNotification(forceNotify = false)
                syncHomeScreenWidget(force = false)
            }
            ACTION_PLAY_PAUSE -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("togglePlayPause")
                } else if (fallbackPlayer != null) {
                    if (currentPlaying) pauseFallback() else resumeOrStartFallback()
                } else {
                    launchMainApp()
                }
            }
            ACTION_PREV -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("prev")
                } else {
                    skipFallback(-1)
                }
            }
            ACTION_NEXT -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("next")
                } else {
                    skipFallback(1)
                }
            }
            ACTION_STOP -> {
                if (RetroMediaBridge.actionListener != null) {
                    RetroMediaBridge.dispatch("stop")
                } else {
                    stopFallbackAndService()
                }
            }
            ACTION_STOP_SERVICE -> {
                releaseFallbackPlayer()
                updateWakeLocks(active = false, isStream = false)
                RetroAudioFocusManager.abandonFocus()
                currentPlaying = false
                currentBuffering = false
                currentLyricLine = ""
                updateStoppedState()
                syncHomeScreenWidget(force = true)
                stopSelf()
            }
        }
        return if (currentPlaying || currentBuffering) START_STICKY else START_NOT_STICKY
    }

    // ---- Android Auto Cold-Start Fallback Playback ----

    private fun playFallbackByMediaId(mediaId: String) {
        RetroMediaBridge.ensureCatalogLoaded(this)
        if (mediaId == MEDIA_ID_SHUFFLE_ALL) {
            val locals = RetroMediaBridge.localTracks
            if (locals.isEmpty()) return
            currentShuffle = true
            RetroMediaBridge.saveShuffleEnabled(this, true)
            val pick = locals[shuffleRng.nextInt(locals.size)]
            playFallbackEntry(pick)
            return
        }
        if (mediaId == MEDIA_ID_SHUFFLE_FAVORITES) {
            val byId = (RetroMediaBridge.localTracks + RetroMediaBridge.radioStations).associateBy { it.id }
            val favs = RetroMediaBridge.favoriteIds.mapNotNull { byId[it] }
            if (favs.isEmpty()) return
            currentShuffle = true
            RetroMediaBridge.saveShuffleEnabled(this, true)
            val pick = favs[shuffleRng.nextInt(favs.size)]
            playFallbackEntry(pick)
            return
        }
        val all = RetroMediaBridge.localTracks + RetroMediaBridge.radioStations
        val entry = all.firstOrNull { it.id == mediaId } ?: return
        playFallbackEntry(entry)
    }

    private fun playFallbackEntry(entry: NativeTrackEntry, resumeMs: Long = 0L) {
        if (entry.uri.isBlank()) return
        RetroAudioFocusManager.requestFocus(this)
        releaseFallbackPlayer()
        fallbackTrack = entry
        RetroMediaBridge.saveLastTrack(this, entry.id, entry.uri)
        currentTitle = entry.title
        currentArtist = entry.artist.ifEmpty { if (entry.isStream) "Radio ${entry.genre}" else entry.album }
        currentAlbum = entry.album.ifEmpty { "RetroTape" }
        currentCoverArtPath = entry.coverArtPath
        currentLyricLine = ""
        currentIsStream = entry.isStream
        currentPositionMs = if (entry.isStream) 0L else resumeMs
        currentDurationMs = 0L
        currentPlaying = false
        currentBuffering = true
        updateWakeLocks(active = true, isStream = entry.isStream)
        updateMediaSessionAndNotification(forceNotify = true)

        try {
            val mp = MediaPlayer().apply {
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build()
                )
                setDataSource(entry.uri)
                setOnPreparedListener { player ->
                    currentBuffering = false
                    currentPlaying = true
                    currentDurationMs = if (entry.isStream || player.duration < 0) 0L else player.duration.toLong()
                    if (!entry.isStream && resumeMs > 1500L && currentDurationMs > resumeMs + 1000L) {
                        try {
                            player.seekTo(resumeMs.toInt())
                            currentPositionMs = resumeMs
                        } catch (_: Exception) {}
                    }
                    player.start()
                    updateMediaSessionAndNotification(forceNotify = true)
                    syncHomeScreenWidget()
                }
                setOnCompletionListener {
                    if (!entry.isStream) {
                        skipFallback(1)
                    }
                }
                setOnErrorListener { _, _, _ ->
                    currentBuffering = false
                    currentPlaying = false
                    updateMediaSessionAndNotification(forceNotify = true)
                    true
                }
                prepareAsync()
            }
            fallbackPlayer = mp
        } catch (_: Exception) {
            currentBuffering = false
            currentPlaying = false
            updateMediaSessionAndNotification(forceNotify = true)
        }
    }

    private fun resumeOrStartFallback() {
        RetroAudioFocusManager.requestFocus(this)
        val mp = fallbackPlayer
        if (mp != null) {
            try {
                mp.setVolume(1.0f, 1.0f)
                mp.start()
                currentPlaying = true
                currentPositionMs = mp.currentPosition.toLong().coerceAtLeast(0L)
                updateWakeLocks(active = true, isStream = currentIsStream)
                updateMediaSessionAndNotification(forceNotify = true)
                syncHomeScreenWidget(force = true)
            } catch (_: Exception) {}
            return
        }
        RetroMediaBridge.ensureCatalogLoaded(this)
        val target = fallbackTrack
            ?: RetroMediaBridge.findLastPlayedTrack(this)
            ?: RetroMediaBridge.localTracks.firstOrNull()
            ?: RetroMediaBridge.radioStations.firstOrNull()
        if (target != null) {
            val savedPos = if (target.isStream) 0L else RetroMediaBridge.loadLastPositionMs(this)
            playFallbackEntry(target, resumeMs = savedPos)
        }
    }

    private fun pauseFallback() {
        val mp = fallbackPlayer ?: return
        try {
            if (mp.isPlaying) {
                mp.pause()
            }
            currentPlaying = false
            currentPositionMs = mp.currentPosition.toLong().coerceAtLeast(0L)
            updateWakeLocks(active = false, isStream = false)
            updateMediaSessionAndNotification(forceNotify = true)
            syncHomeScreenWidget(force = true)
        } catch (_: Exception) {}
    }

    private fun skipFallback(delta: Int) {
        RetroMediaBridge.ensureCatalogLoaded(this)
        val isStream = fallbackTrack?.isStream ?: false
        val list = if (isStream) RetroMediaBridge.radioStations else RetroMediaBridge.localTracks
        if (list.isEmpty()) return
        val curIdx = list.indexOfFirst { it.id == fallbackTrack?.id }
        val nextIdx = if (currentShuffle && delta > 0 && !isStream && list.size > 1) {
            var candidate = shuffleRng.nextInt(list.size)
            if (candidate == curIdx) {
                candidate = (candidate + 1) % list.size
            }
            candidate
        } else if (curIdx < 0) {
            0
        } else {
            ((curIdx + delta) % list.size + list.size) % list.size
        }
        playFallbackEntry(list[nextIdx])
    }

    private fun stopFallbackAndService() {
        releaseFallbackPlayer()
        RetroAudioFocusManager.abandonFocus()
        currentPlaying = false
        currentBuffering = false
        currentLyricLine = ""
        updateStoppedState()
        syncHomeScreenWidget()
        stopSelf()
    }

    private fun releaseFallbackPlayer() {
        try {
            fallbackPlayer?.stop()
        } catch (_: Exception) {}
        try {
            fallbackPlayer?.release()
        } catch (_: Exception) {}
        fallbackPlayer = null
    }

    private fun launchMainApp() {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        startActivity(openIntent)
    }

    private fun syncHomeScreenWidget(force: Boolean = false) {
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
            force = force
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

    private fun decodeCoverBitmap(path: String): Bitmap? {
        if (path.isBlank()) return null
        val file = File(path)
        if (!file.exists() || !file.isFile) return null
        return try {
            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
            var sample = 1
            while (bounds.outWidth / sample > 512 || bounds.outHeight / sample > 512) {
                sample *= 2
            }
            val opts = BitmapFactory.Options().apply { inSampleSize = sample }
            val decoded = BitmapFactory.decodeFile(path, opts) ?: return null
            val scaled = Bitmap.createScaledBitmap(decoded, 256, 256, true)
            if (scaled !== decoded) decoded.recycle()
            scaled
        } catch (_: Exception) {
            null
        }
    }

    private fun getArtworkBitmap(accentColor: Int, coverArtPath: String): Bitmap {
        val key = if (coverArtPath.isNotBlank()) "cover:$coverArtPath" else "cassette:$accentColor"
        if (cachedArtwork != null && cachedArtKey == key) {
            return cachedArtwork!!
        }

        val realCover = decodeCoverBitmap(coverArtPath)
        if (realCover != null) {
            cachedArtKey = key
            cachedArtwork = realCover
            return realCover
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

        cachedArtKey = key
        cachedArtwork = bmp
        return bmp
    }

    private fun updateMediaSessionAndNotification(forceNotify: Boolean) {
        val screenOn = isScreenInteractive()
        val durationForMetadata = if (currentIsStream || currentDurationMs <= 0L) -1L else currentDurationMs
        val pbStateCode = when {
            currentBuffering -> PlaybackState.STATE_BUFFERING
            currentPlaying -> PlaybackState.STATE_PLAYING
            else -> PlaybackState.STATE_PAUSED
        }

        // Core track identity (excludes live lyric line changes!)
        val coreTrackSig = "$currentTitle|$currentArtist|$currentAlbum|$durationForMetadata|$currentCoverArtPath|$currentAccentColor"
        val pbSig = "$pbStateCode|$currentIsStream|$currentShuffle"

        // ULTRA-LOW-POWER SCREEN-OFF GUARD:
        // When screen is completely OFF and neither track nor play-state changed
        // (e.g. only a lyric verse advanced in the user's pocket), skip ALL heavy
        // MediaMetadata bitmap Binder IPC and NotificationManager.notify() calls!
        // Screen-ON receiver will refresh lock-screen lyrics instantly upon wake.
        if (!screenOn &&
            !forceNotify &&
            isInForeground &&
            coreTrackSig == lastCoreTrackSignature &&
            pbSig == lastPlaybackSignature
        ) {
            return
        }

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

        val artwork = getArtworkBitmap(currentAccentColor, currentCoverArtPath)
        val metadataSig = "$coreTrackSig|$displayedArtist|$displayedAlbum"

        // Avoid re-serializing the 262 KB artwork Bitmap over Binder when metadata did not change!
        if (forceNotify || metadataSig != lastMetadataSignature) {
            val metadata = MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
                .putString(MediaMetadata.METADATA_KEY_ARTIST, displayedArtist)
                .putString(MediaMetadata.METADATA_KEY_ALBUM, displayedAlbum)
                .putLong(MediaMetadata.METADATA_KEY_DURATION, durationForMetadata)
                .putBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART, artwork)
                .putBitmap(MediaMetadata.METADATA_KEY_ART, artwork)
                .build()
            mediaSession.setMetadata(metadata)
            lastMetadataSignature = metadataSig
            lastCoreTrackSignature = coreTrackSig
        }

        if (forceNotify || pbSig != lastPlaybackSignature) {
            val actions = PlaybackState.ACTION_PLAY or
                PlaybackState.ACTION_PAUSE or
                PlaybackState.ACTION_PLAY_PAUSE or
                PlaybackState.ACTION_STOP or
                PlaybackState.ACTION_SKIP_TO_PREVIOUS or
                PlaybackState.ACTION_SKIP_TO_NEXT or
                (if (!currentIsStream) PlaybackState.ACTION_SEEK_TO else 0L)

            val shuffleCustomAction = PlaybackState.CustomAction.Builder(
                CUSTOM_ACTION_TOGGLE_SHUFFLE,
                if (currentShuffle) "Aleatorio: ON" else "Aleatorio: OFF",
                if (currentShuffle) R.drawable.ic_media_shuffle_on else R.drawable.ic_media_shuffle_off
            ).build()

            val playbackState = PlaybackState.Builder()
                .setActions(actions)
                .addCustomAction(shuffleCustomAction)
                .setState(
                    pbStateCode,
                    currentPositionMs,
                    if (currentPlaying) 1.0f else 0.0f
                )
                .build()
            mediaSession.setPlaybackState(playbackState)
            lastPlaybackSignature = pbSig
        }
        mediaSession.isActive = true

        // Power optimization: avoid calling startForeground() repeatedly when already foreground
        // and skip redundant notificationManager.notify() if visual content did not change.
        val notifSignature = "$currentTitle|$displayedArtist|$displayedAlbum|$currentPlaying|$currentBuffering|$currentAccentColor|$currentCoverArtPath"
        val shouldStartFg = currentPlaying || currentBuffering

        if (shouldStartFg) {
            if (!isInForeground) {
                val notification = buildMediaNotification(artwork, displayedArtist, displayedAlbum)
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    startForeground(
                        NOTIFICATION_ID,
                        notification,
                        ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
                    )
                } else {
                    startForeground(NOTIFICATION_ID, notification)
                }
                isInForeground = true
                RetroMediaBridge.isServiceInForeground = true
                lastNotificationSignature = notifSignature
            } else if (forceNotify || notifSignature != lastNotificationSignature) {
                val notification = buildMediaNotification(artwork, displayedArtist, displayedAlbum)
                notificationManager.notify(NOTIFICATION_ID, notification)
                lastNotificationSignature = notifSignature
            }
        } else {
            if (isInForeground) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                    stopForeground(STOP_FOREGROUND_DETACH)
                } else {
                    @Suppress("DEPRECATION")
                    stopForeground(false)
                }
                isInForeground = false
                RetroMediaBridge.isServiceInForeground = false
            }
            if (forceNotify || notifSignature != lastNotificationSignature) {
                val notification = buildMediaNotification(artwork, displayedArtist, displayedAlbum)
                notificationManager.notify(NOTIFICATION_ID, notification)
                lastNotificationSignature = notifSignature
            }
        }
    }

    private fun updateStoppedState() {
        val playbackState = PlaybackState.Builder()
            .setActions(PlaybackState.ACTION_PLAY)
            .setState(PlaybackState.STATE_STOPPED, 0L, 0.0f)
            .build()
        mediaSession.setPlaybackState(playbackState)
        mediaSession.isActive = false
        isInForeground = false
        RetroMediaBridge.isServiceInForeground = false
        lastNotificationSignature = ""
        lastMetadataSignature = ""
        lastCoreTrackSignature = ""
        lastPlaybackSignature = ""
        updateWakeLocks(active = false, isStream = false)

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
        RetroMediaBridge.ensureCatalogLoaded(this)
        val extras = Bundle().apply {
            putBoolean("android.media.browse.CONTENT_STYLE_SUPPORTED", true)
            putInt("android.media.browse.CONTENT_STYLE_BROWSABLE_HINT", 1)
            putInt("android.media.browse.CONTENT_STYLE_PLAYABLE_HINT", 1)
        }
        return BrowserRoot(ROOT_ID, extras)
    }

    override fun onLoadChildren(
        parentId: String,
        result: Result<MutableList<MediaBrowser.MediaItem>>
    ) {
        RetroMediaBridge.ensureCatalogLoaded(this)
        val items = mutableListOf<MediaBrowser.MediaItem>()

        fun folderItem(id: String, title: String, subtitle: String? = null): MediaBrowser.MediaItem {
            val builder = MediaDescription.Builder()
                .setMediaId(id)
                .setTitle(title)
            if (!subtitle.isNullOrEmpty()) {
                builder.setSubtitle(subtitle)
            }
            return MediaBrowser.MediaItem(builder.build(), MediaBrowser.MediaItem.FLAG_BROWSABLE)
        }

        fun playableItem(entry: NativeTrackEntry): MediaBrowser.MediaItem {
            val desc = MediaDescription.Builder()
                .setMediaId(entry.id)
                .setTitle(entry.title)
                .setSubtitle(entry.artist.ifEmpty { entry.album })
                .build()
            return MediaBrowser.MediaItem(desc, MediaBrowser.MediaItem.FLAG_PLAYABLE)
        }

        when {
            parentId == ROOT_ID -> {
                val localCount = RetroMediaBridge.localTracks.size
                if (localCount > 0) {
                    val shuffleAllDesc = MediaDescription.Builder()
                        .setMediaId(MEDIA_ID_SHUFFLE_ALL)
                        .setTitle("Reproducir todo aleatorio")
                        .setSubtitle("Mezclar $localCount pista(s) de tu biblioteca")
                        .build()
                    items.add(MediaBrowser.MediaItem(shuffleAllDesc, MediaBrowser.MediaItem.FLAG_PLAYABLE))
                }
                val favCount = RetroMediaBridge.favoriteIds.size
                if (favCount > 0) {
                    items.add(
                        folderItem(
                            FOLDER_FAVORITES,
                            "Favoritos",
                            "$favCount pista(s)"
                        )
                    )
                }
                if (RetroMediaBridge.mixtapes.isNotEmpty()) {
                    items.add(
                        folderItem(
                            FOLDER_MIXTAPES,
                            "Mixtapes",
                            "${RetroMediaBridge.mixtapes.size} cinta(s)"
                        )
                    )
                }
                items.add(
                    folderItem(
                        FOLDER_LIBRARY,
                        "Biblioteca Local",
                        "$localCount pista(s)"
                    )
                )
                val albumCount = RetroMediaBridge.localTracks
                    .map { it.album }
                    .filter { it.isNotEmpty() }
                    .distinct()
                    .size
                if (albumCount > 0) {
                    items.add(
                        folderItem(
                            FOLDER_ALBUMS,
                            "Carpetas / Álbumes",
                            "$albumCount carpeta(s)"
                        )
                    )
                }
                items.add(folderItem(FOLDER_METAL, "Radios Metal"))
                items.add(folderItem(FOLDER_ROCK, "Radios Rock"))
                items.add(folderItem(FOLDER_RADIOS, "Todas las Emisoras"))
            }
            parentId == FOLDER_FAVORITES -> {
                val byId = (RetroMediaBridge.localTracks + RetroMediaBridge.radioStations)
                    .associateBy { it.id }
                val favTracks = RetroMediaBridge.favoriteIds.mapNotNull { byId[it] }
                if (favTracks.size >= 2) {
                    val shuffleFavDesc = MediaDescription.Builder()
                        .setMediaId(MEDIA_ID_SHUFFLE_FAVORITES)
                        .setTitle("Mezclar favoritos")
                        .setSubtitle("Reproducción aleatoria (${favTracks.size} pistas)")
                        .build()
                    items.add(MediaBrowser.MediaItem(shuffleFavDesc, MediaBrowser.MediaItem.FLAG_PLAYABLE))
                }
                favTracks.forEach { items.add(playableItem(it)) }
            }
            parentId == FOLDER_MIXTAPES -> {
                RetroMediaBridge.mixtapes.forEach { mix ->
                    val count = mix.sideAIds.size + mix.sideBIds.size
                    items.add(
                        folderItem(
                            MIXTAPE_PREFIX + mix.id,
                            mix.name,
                            "Lado A (${mix.sideAIds.size}) · Lado B (${mix.sideBIds.size}) · $count pistas"
                        )
                    )
                }
            }
            parentId.startsWith(MIXTAPE_PREFIX) -> {
                val mixId = parentId.removePrefix(MIXTAPE_PREFIX)
                val mix = RetroMediaBridge.mixtapes.firstOrNull { it.id == mixId }
                if (mix != null) {
                    val byId = (RetroMediaBridge.localTracks + RetroMediaBridge.radioStations)
                        .associateBy { it.id }
                    (mix.sideAIds + mix.sideBIds).forEach { tid ->
                        byId[tid]?.let { items.add(playableItem(it)) }
                    }
                }
            }
            parentId == FOLDER_LIBRARY -> {
                if (RetroMediaBridge.localTracks.size >= 2) {
                    val shuffleLibDesc = MediaDescription.Builder()
                        .setMediaId(MEDIA_ID_SHUFFLE_ALL)
                        .setTitle("Reproducir todo aleatorio")
                        .setSubtitle("Mezclar ${RetroMediaBridge.localTracks.size} pistas")
                        .build()
                    items.add(MediaBrowser.MediaItem(shuffleLibDesc, MediaBrowser.MediaItem.FLAG_PLAYABLE))
                }
                RetroMediaBridge.localTracks.take(500).forEach { items.add(playableItem(it)) }
            }
            parentId == FOLDER_ALBUMS -> {
                val grouped = RetroMediaBridge.localTracks
                    .filter { it.album.isNotEmpty() }
                    .groupBy { it.album }
                grouped.keys.sortedBy { it.lowercase() }.forEach { albumName ->
                    val count = grouped[albumName]?.size ?: 0
                    items.add(
                        folderItem(
                            ALBUM_PREFIX + albumName,
                            albumName,
                            "$count pista(s)"
                        )
                    )
                }
            }
            parentId.startsWith(ALBUM_PREFIX) -> {
                val albumName = parentId.removePrefix(ALBUM_PREFIX)
                RetroMediaBridge.localTracks
                    .filter { it.album == albumName }
                    .take(300)
                    .forEach { items.add(playableItem(it)) }
            }
            parentId == FOLDER_METAL -> {
                RetroMediaBridge.radioStations
                    .filter { it.genre.equals("Metal", ignoreCase = true) }
                    .forEach { items.add(playableItem(it)) }
            }
            parentId == FOLDER_ROCK -> {
                RetroMediaBridge.radioStations
                    .filter { it.genre.equals("Rock", ignoreCase = true) }
                    .forEach { items.add(playableItem(it)) }
            }
            parentId == FOLDER_RADIOS -> {
                RetroMediaBridge.radioStations.forEach { items.add(playableItem(it)) }
            }
        }
        result.sendResult(items)
    }

    override fun onDestroy() {
        try {
            unregisterReceiver(becomingNoisyReceiver)
        } catch (_: Exception) {}
        try {
            unregisterReceiver(screenOnReceiver)
        } catch (_: Exception) {}
        releaseFallbackPlayer()
        updateWakeLocks(active = false, isStream = false)
        RetroAudioFocusManager.abandonFocus()
        RetroMediaBridge.isServiceInForeground = false
        if (RetroMediaBridge.activeService === this) {
            RetroMediaBridge.activeService = null
        }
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
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.audiofx.Visualizer
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private val permChannelName = "com.fleond.retrotape/permissions"
    private val mediaChannelName = "com.fleond.retrotape/media"
    private val audioPermRequestCode = 4084
    private val notifPermRequestCode = 4085
    private val recordPermRequestCode = 4086
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingNotifResult: MethodChannel.Result? = null
    private var pendingVisualizerResult: MethodChannel.Result? = null
    private var mediaChannel: MethodChannel? = null
    private var audioVisualizer: Visualizer? = null
    private val uiHandler = Handler(Looper.getMainLooper())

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
                            putExtra(RetroMediaService.EXTRA_COVER_ART_PATH, call.argument<String>("coverArtPath") ?: "")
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
                            putExtra(RetroMediaService.EXTRA_SHUFFLE, call.argument<Boolean>("shuffleEnabled") ?: false)
                        }
                        val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                        val isBuffering = call.argument<Boolean>("isBuffering") ?: false
                        if ((isPlaying || isBuffering) && !RetroMediaBridge.isServiceInForeground) {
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
                "requestAudioFocus" -> {
                    val granted = RetroAudioFocusManager.requestFocus(this)
                    result.success(granted)
                }
                "abandonAudioFocus" -> {
                    RetroAudioFocusManager.abandonFocus()
                    result.success(true)
                }
                "startAudioVisualizer" -> {
                    if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
                        != PackageManager.PERMISSION_GRANTED
                    ) {
                        pendingVisualizerResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.RECORD_AUDIO),
                            recordPermRequestCode
                        )
                    } else {
                        result.success(startNativeVisualizer())
                    }
                }
                "stopAudioVisualizer" -> {
                    stopNativeVisualizer()
                    result.success(true)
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
                "isIgnoringBatteryOptimizations" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        result.success(pm?.isIgnoringBatteryOptimizations(packageName) ?: true)
                    } else {
                        result.success(true)
                    }
                }
                "requestIgnoreBatteryOptimizations" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                        if (pm?.isIgnoringBatteryOptimizations(packageName) == true) {
                            result.success(true)
                        } else {
                            try {
                                val intent = Intent(
                                    Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                                    Uri.parse("package:$packageName")
                                )
                                startActivity(intent)
                                result.success(true)
                            } catch (_: Exception) {
                                try {
                                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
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
                                uri = (it["uri"] as? String) ?: "",
                                coverArtPath = (it["coverArtPath"] as? String) ?: "",
                                isStream = (it["isStream"] as? Boolean) ?: false
                            )
                        }

                    @Suppress("UNCHECKED_CAST")
                    val favsRaw = call.argument<List<String>>("favoriteIds") ?: emptyList()
                    @Suppress("UNCHECKED_CAST")
                    val mixRaw = call.argument<List<Map<String, Any?>>>("mixtapes") ?: emptyList()

                    val mappedMix = mixRaw.mapNotNull { m ->
                        val id = (m["id"] as? String) ?: return@mapNotNull null
                        val name = (m["name"] as? String) ?: "Mixtape"
                        @Suppress("UNCHECKED_CAST")
                        val sideA = (m["sideATrackIds"] as? List<String>) ?: emptyList()
                        @Suppress("UNCHECKED_CAST")
                        val sideB = (m["sideBTrackIds"] as? List<String>) ?: emptyList()
                        NativeMixtapeEntry(id, name, sideA, sideB)
                    }

                    RetroMediaBridge.saveCatalog(
                        this,
                        mapEntries(localsRaw),
                        mapEntries(radiosRaw),
                        favsRaw.toSet(),
                        mappedMix
                    )
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startNativeVisualizer(): Boolean {
        stopNativeVisualizer()
        return try {
            val range = Visualizer.getCaptureSizeRange()
            val captureSize = range[0].coerceAtLeast(128)
            val rate = (Visualizer.getMaxCaptureRate() / 2).coerceAtLeast(8000)
            val vis = Visualizer(0).apply {
                this.captureSize = captureSize
                setDataCaptureListener(
                    object : Visualizer.OnDataCaptureListener {
                        override fun onWaveFormDataCapture(
                            visualizer: Visualizer?,
                            waveform: ByteArray?,
                            samplingRate: Int
                        ) {
                            if (waveform == null || waveform.isEmpty()) return
                            var sumEven = 0.0
                            var sumOdd = 0.0
                            var countEven = 0
                            var countOdd = 0
                            for (i in waveform.indices) {
                                val centered = ((waveform[i].toInt() and 0xFF) - 128) / 128.0
                                val sq = centered * centered
                                if (i % 2 == 0) {
                                    sumEven += sq
                                    countEven++
                                } else {
                                    sumOdd += sq
                                    countOdd++
                                }
                            }
                            val rmsL = if (countEven > 0) sqrt(sumEven / countEven) else 0.0
                            val rmsR = if (countOdd > 0) sqrt(sumOdd / countOdd) else 0.0
                            val left = (rmsL * 2.4).coerceIn(0.0, 1.0)
                            val right = (rmsR * 2.4).coerceIn(0.0, 1.0)
                            uiHandler.post {
                                mediaChannel?.invokeMethod(
                                    "onAudioLevel",
                                    hashMapOf("left" to left, "right" to right)
                                )
                            }
                        }

                        override fun onFftDataCapture(
                            visualizer: Visualizer?,
                            fft: ByteArray?,
                            samplingRate: Int
                        ) {
                            // Waveform RMS capture only for minimal CPU usage.
                        }
                    },
                    rate,
                    true,
                    false
                )
                enabled = true
            }
            audioVisualizer = vis
            true
        } catch (_: Exception) {
            stopNativeVisualizer()
            false
        }
    }

    private fun stopNativeVisualizer() {
        try {
            audioVisualizer?.enabled = false
            audioVisualizer?.release()
        } catch (_: Exception) {}
        audioVisualizer = null
    }

    override fun onPause() {
        // Immediately stop native audio Visualizer when backgrounded or screen locks
        stopNativeVisualizer()
        super.onPause()
    }

    override fun onDestroy() {
        stopNativeVisualizer()
        RetroMediaBridge.actionListener = null
        super.onDestroy()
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
        } else if (requestCode == recordPermRequestCode) {
            val ok = if (granted) startNativeVisualizer() else false
            pendingVisualizerResult?.success(ok)
            pendingVisualizerResult = null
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
            '    <uses-permission android:name="android.permission.ACCESS_WIFI_STATE" />',
            '    <uses-permission android:name="android.permission.WAKE_LOCK" />',
            '    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" />',
            '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE" />',
            '    <uses-permission android:name="android.permission.FOREGROUND_SERVICE_MEDIA_PLAYBACK" />',
            '    <uses-permission android:name="android.permission.POST_NOTIFICATIONS" />',
            '    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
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
        '    <string name="retrotape_widget_desc">Widget cassette retro animado para controlar tu música desde la pantalla de inicio</string>\n'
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
        '    tools:keep="@drawable/ic_stat_cassette,@drawable/ic_media_prev,@drawable/ic_media_play,@drawable/ic_media_pause,@drawable/ic_media_next,@drawable/ic_media_stop,@drawable/ic_media_shuffle_on,@drawable/ic_media_shuffle_off,@drawable/widget_btn_bg,@layout/widget_retro_cassette,@xml/retro_cassette_widget_info,@xml/automotive_app_desc" />\n',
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
