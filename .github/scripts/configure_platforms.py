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
            # Dark rounded square background
            dx = max(0.0, abs(nx - 0.5) - 0.36)
            dy = max(0.0, abs(ny - 0.5) - 0.36)
            if dx * dx + dy * dy > 0.14 * 0.14:
                set_px(x, y, 0, 0, 0, 0)
                continue

            # Base charcoal background
            r, g, b = 18, 21, 28

            # Cassette shell rectangle
            if 0.12 <= nx <= 0.88 and 0.24 <= ny <= 0.76:
                r, g, b = 42, 44, 52
                # Label area
                if 0.17 <= nx <= 0.83 and 0.29 <= ny <= 0.62:
                    if ny <= 0.36:
                        r, g, b = 200, 40, 41  # TDK crimson header
                    else:
                        r, g, b = 243, 235, 216  # Cream paper label
                # Center window cavity
                if 0.26 <= nx <= 0.74 and 0.42 <= ny <= 0.58:
                    r, g, b = 16, 18, 22
                # Bottom trapezoid bridge
                if 0.26 <= nx <= 0.74 and 0.65 <= ny <= 0.76:
                    r, g, b = 28, 30, 36

                # Left & right tape spools + hubs
                for cx, tape_r in ((0.36, 0.095), (0.64, 0.075)):
                    dist = ((nx - cx) ** 2 + (ny - 0.50) ** 2) ** 0.5
                    if dist <= 0.032:
                        r, g, b = 24, 24, 28
                    elif dist <= 0.055:
                        r, g, b = 245, 185, 66  # Warm amber hub
                    elif dist <= tape_r and 0.42 <= ny <= 0.58:
                        r, g, b = 64, 38, 30  # Magnetic tape pack

            set_px(x, y, r, g, b, 255)

    return make_png(size, size, bytes(pixels))


def configure_android() -> None:
    manifest_path = Path("android/app/src/main/AndroidManifest.xml")
    if manifest_path.exists():
        text = manifest_path.read_text(encoding="utf-8")
        permissions = [
            '    <uses-permission android:name="android.permission.INTERNET" />',
            '    <uses-permission android:name="android.permission.WAKE_LOCK" />',
            '    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO" />',
            '    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />',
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
                '<application\n        android:usesCleartextTraffic="true"',
                1,
            )

        manifest_path.write_text(text, encoding="utf-8")
        print("Configured AndroidManifest.xml")

    # Generate crisp launcher icons for all densities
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
