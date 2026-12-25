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
}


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
        const val EXTRA_PLAYING = "isPlaying"
        const val EXTRA_BUFFERING = "isBuffering"
        const val EXTRA_POSITION_MS = "positionMs"
        const val EXTRA_DURATION_MS = "durationMs"
        const val EXTRA_IS_STREAM = "isStream"
        const val EXTRA_ACCENT_COLOR = "accentColor"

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
    private var currentPlaying: Boolean = false
    private var currentBuffering: Boolean = false
    private var currentPositionMs: Long = 0L
    private var currentDurationMs: Long = 0L
    private var currentIsStream: Boolean = false
    private var currentAccentColor: Int = 0xFFD9AE52.toInt()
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
                currentPlaying = intent.getBooleanExtra(EXTRA_PLAYING, false)
                currentBuffering = intent.getBooleanExtra(EXTRA_BUFFERING, false)
                currentPositionMs = intent.getLongExtra(EXTRA_POSITION_MS, 0L)
                currentDurationMs = intent.getLongExtra(EXTRA_DURATION_MS, 0L)
                currentIsStream = intent.getBooleanExtra(EXTRA_IS_STREAM, false)
                currentAccentColor = intent.getIntExtra(EXTRA_ACCENT_COLOR, currentAccentColor)

                updateMediaSessionAndNotification()
            }
            ACTION_PLAY_PAUSE -> RetroMediaBridge.dispatch("togglePlayPause")
            ACTION_PREV -> RetroMediaBridge.dispatch("prev")
            ACTION_NEXT -> RetroMediaBridge.dispatch("next")
            ACTION_STOP -> RetroMediaBridge.dispatch("stop")
            ACTION_STOP_SERVICE -> {
                currentPlaying = false
                currentBuffering = false
                updateStoppedState()
                stopSelf()
            }
        }
        return START_NOT_STICKY
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Reproducción RetroTape",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "Controles de música en notificaciones, isla y pantalla bloqueada"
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

        // Deep dark studio gradient background
        paint.shader = LinearGradient(
            0f, 0f, size.toFloat(), size.toFloat(),
            Color.rgb(24, 28, 38), Color.rgb(10, 12, 18),
            Shader.TileMode.CLAMP
        )
        canvas.drawRect(0f, 0f, size.toFloat(), size.toFloat(), paint)
        paint.shader = null

        // Cassette shell
        paint.color = Color.rgb(34, 37, 46)
        canvas.drawRoundRect(RectF(22f, 58f, 234f, 198f), 14f, 14f, paint)

        // Label body
        paint.color = Color.rgb(22, 24, 30)
        canvas.drawRoundRect(RectF(36f, 70f, 220f, 162f), 8f, 8f, paint)

        // Accent header stripe matching active cassette skin
        paint.color = accentColor
        canvas.drawRoundRect(RectF(36f, 70f, 220f, 88f), 6f, 6f, paint)

        // Center viewing window
        paint.color = Color.rgb(10, 12, 16)
        canvas.drawRoundRect(RectF(56f, 106f, 200f, 150f), 14f, 14f, paint)

        // Tape spools + bright hubs
        paint.color = Color.rgb(54, 32, 24)
        canvas.drawCircle(92f, 128f, 22f, paint)
        canvas.drawCircle(164f, 128f, 18f, paint)

        paint.color = accentColor
        canvas.drawCircle(92f, 128f, 12f, paint)
        canvas.drawCircle(164f, 128f, 12f, paint)

        paint.color = Color.rgb(16, 18, 22)
        canvas.drawCircle(92f, 128f, 6f, paint)
        canvas.drawCircle(164f, 128f, 6f, paint)

        // Bottom trapezoid bridge
        paint.color = Color.rgb(24, 26, 33)
        canvas.drawRoundRect(RectF(62f, 172f, 194f, 198f), 6f, 6f, paint)

        cachedArtColor = accentColor
        cachedArtwork = bmp
        return bmp
    }

    private fun updateMediaSessionAndNotification() {
        val artwork = getArtworkBitmap(currentAccentColor)
        val durationForMetadata = if (currentIsStream || currentDurationMs <= 0L) -1L else currentDurationMs

        val metadata = MediaMetadata.Builder()
            .putString(MediaMetadata.METADATA_KEY_TITLE, currentTitle)
            .putString(MediaMetadata.METADATA_KEY_ARTIST, currentArtist)
            .putString(MediaMetadata.METADATA_KEY_ALBUM, currentAlbum)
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

        val notification = buildMediaNotification(artwork)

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

    private fun buildMediaNotification(artwork: Bitmap): Notification {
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
            .setContentText(currentArtist)
            .setSubText(currentAlbum)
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
                            putExtra(RetroMediaService.EXTRA_PLAYING, call.argument<Boolean>("isPlaying") ?: false)
                            putExtra(RetroMediaService.EXTRA_BUFFERING, call.argument<Boolean>("isBuffering") ?: false)
                            putExtra(RetroMediaService.EXTRA_POSITION_MS, (call.argument<Number>("positionMs")?.toLong()) ?: 0L)
                            putExtra(RetroMediaService.EXTRA_DURATION_MS, (call.argument<Number>("durationMs")?.toLong()) ?: 0L)
                            putExtra(RetroMediaService.EXTRA_IS_STREAM, call.argument<Boolean>("isStream") ?: false)
                            putExtra(RetroMediaService.EXTRA_ACCENT_COLOR, (call.argument<Number>("accentColor")?.toInt()) ?: 0xFFD9AE52.toInt())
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
        print("Configured AndroidManifest.xml with native RetroMediaService")

    xml_dir = Path("android/app/src/main/res/xml")
    xml_dir.mkdir(parents=True, exist_ok=True)
    (xml_dir / "automotive_app_desc.xml").write_text(
        AUTOMOTIVE_APP_DESC_XML,
        encoding="utf-8",
    )
    print("Created automotive_app_desc.xml")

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
        '    tools:keep="@drawable/ic_stat_cassette,@drawable/ic_media_prev,@drawable/ic_media_play,@drawable/ic_media_pause,@drawable/ic_media_next,@drawable/ic_media_stop,@xml/automotive_app_desc" />\n',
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
        print(f"Configured MainActivity.kt and RetroMediaService.kt in {kt_dir}")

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
