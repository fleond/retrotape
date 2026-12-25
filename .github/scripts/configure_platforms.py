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
    """Draws a crisp retro cassette icon at the given square resolution."""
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


# Monochrome white-on-transparent cassette icon required by Android 13-16
# status bar, media notifications, Dynamic Island / Live Capsules, and Lock Screen.
NOTIFICATION_ICON_XML = """<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="24dp"
    android:height="24dp"
    android:viewportWidth="24"
    android:viewportHeight="24">
    <path
        android:fillColor="#FFFFFFFF"
        android:pathData="M4,5C2.9,5 2,5.9 2,7v10c0,1.1 0.9,2 2,2h16c1.1,0 2,-0.9 2,-2V7c0,-1.1 -0.9,-2 -2,-2H4zM4,7h16v10h-2.2l-1.2,-2.4C16.3,14.2 15.8,14 15.3,14H8.7c-0.5,0 -1,0.2 -1.3,0.6L6.2,17H4V7zM7.5,9C6.1,9 5,10.1 5,11.5S6.1,14 7.5,14S10,12.9 10,11.5S8.9,9 7.5,9zM7.5,12.4c-0.5,0 -0.9,-0.4 -0.9,-0.9s0.4,-0.9 0.9,-0.9s0.9,0.4 0.9,0.9S8,12.4 7.5,12.4zM16.5,9c-1.4,0 -2.5,1.1 -2.5,2.5s1.1,2.5 2.5,2.5S19,12.9 19,11.5S17.9,9 16.5,9zM16.5,12.4c-0.5,0 -0.9,-0.4 -0.9,-0.9s0.4,-0.9 0.9,-0.9s0.9,0.4 0.9,0.9S17,12.4 16.5,12.4zM10.5,10.8h3v1.4h-3V10.8z" />
</vector>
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
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val channelName = "com.fleond.retrotape/permissions"
    private val audioPermRequestCode = 4084
    private val notifPermRequestCode = 4085
    private var pendingAudioResult: MethodChannel.Result? = null
    private var pendingNotifResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Keep monochrome notification icon & automotive descriptor from R8 resource shrinking
        val keptNotifIcon = R.drawable.ic_stat_cassette
        if (keptNotifIcon == 0) return
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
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

ANDROID_AUTO_COMPONENTS = """
        <meta-data
            android:name="com.google.android.gms.car.application"
            android:resource="@xml/automotive_app_desc" />

        <service
            android:name="com.ryanheise.audioservice.AudioService"
            android:foregroundServiceType="mediaPlayback"
            android:exported="true"
            tools:ignore="Instantiatable">
            <intent-filter>
                <action android:name="android.media.browse.MediaBrowserService" />
            </intent-filter>
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
        </service>

        <receiver
            android:name="com.ryanheise.audioservice.MediaButtonReceiver"
            android:exported="true">
            <intent-filter>
                <action android:name="android.intent.action.MEDIA_BUTTON" />
            </intent-filter>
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

        if "xmlns:tools=" not in text:
            text = text.replace(
                'xmlns:android="http://schemas.android.com/apk/res/android"',
                'xmlns:android="http://schemas.android.com/apk/res/android"\n    xmlns:tools="http://schemas.android.com/tools"',
                1,
            )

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

        if "com.ryanheise.audioservice.AudioService" not in text:
            text = text.replace(
                "</application>",
                ANDROID_AUTO_COMPONENTS + "\n    </application>",
                1,
            )

        manifest_path.write_text(text, encoding="utf-8")
        print("Configured AndroidManifest.xml with Android Auto & AudioService")

    # Create automotive_app_desc.xml for Android Auto media support
    xml_dir = Path("android/app/src/main/res/xml")
    xml_dir.mkdir(parents=True, exist_ok=True)
    (xml_dir / "automotive_app_desc.xml").write_text(
        AUTOMOTIVE_APP_DESC_XML,
        encoding="utf-8",
    )
    print("Created automotive_app_desc.xml for Android Auto")

    # Create monochrome white cassette notification icon for Android 13-16
    drawable_dir = Path("android/app/src/main/res/drawable")
    drawable_dir.mkdir(parents=True, exist_ok=True)
    (drawable_dir / "ic_stat_cassette.xml").write_text(
        NOTIFICATION_ICON_XML,
        encoding="utf-8",
    )
    print("Created monochrome drawable/ic_stat_cassette.xml notification icon")

    # Prevent R8/AAPT2 resource shrinker from stripping dynamically-loaded icons
    raw_dir = Path("android/app/src/main/res/raw")
    raw_dir.mkdir(parents=True, exist_ok=True)
    (raw_dir / "keep.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<resources xmlns:tools="http://schemas.android.com/tools"\n'
        '    tools:keep="@drawable/ic_stat_cassette,@xml/automotive_app_desc,@mipmap/ic_launcher" />\n',
        encoding="utf-8",
    )
    print("Created res/raw/keep.xml to protect notification resources from R8")

    configure_android_gradle_signing()

    kt_candidates = list(Path("android/app/src/main/kotlin").rglob("MainActivity.kt"))
    if kt_candidates:
        kt_candidates[0].write_text(MAIN_ACTIVITY_KT, encoding="utf-8")
        print(f"Configured {kt_candidates[0]} extending AudioServiceActivity")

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
