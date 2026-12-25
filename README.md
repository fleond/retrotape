# RetroTape 📼

Reproductor de música retro multiplataforma (**Android APK**, **Windows** y **Linux**) construido en **Flutter**, con animaciones de cassettes clásicos, física realista de carretes, medidor VU y sonidos mecánicos.

## Características
- **4 diseños de cassette intercambiables:**
  - *TDK D-90 Clásico* (crema y rojo)
  - *Maxell XL-II Cromado* (negro y dorado metálico)
  - *Clear Smoke '90s* (acrílico ahumado transparente con rodillos internos visibles)
  - *Synthwave Neón '84* (índigo, magenta y cian)
- **Física realista de cinta:** el radio del carrete izquierdo disminuye mientras el derecho crece según el progreso de la pista, y cada carrete ajusta su velocidad angular como un cassette físico real.
- **Botones mecánicos con sonidos WAV integrados:** Play, Pause, Stop, REW, FF y Eject con efectos sonoros táctiles (activables/desactivables).
- **Medidor VU estéreo:** alterna entre agujas analógicas retro y barras LED segmentadas.
- **Música local + Emisoras Online:** reproduce archivos locales (`MP3`, `FLAC`, `WAV`, `OGG`, `M4A`, `AAC`, `OPUS`) y streams de radio por URL (incluye emisoras libres precargadas y botón para añadir tus propias URLs).
- **Compilación automática en la nube (GitHub Actions):** genera el `.apk` de Android, el ejecutable de Windows y el paquete de Linux automáticamente en cada push.

## Descargar builds compilados
Ve a la pestaña **Actions** de este repositorio, abre la última ejecución exitosa de **Build RetroTape (Android, Windows & Linux)** y descarga en la sección **Artifacts**:
- `retrotape-android-apk` → contiene `RetroTape-release.apk` (listo para instalar en Android)
- `retrotape-windows-x64` → aplicación portátil para Windows
- `retrotape-linux-x64` → aplicación portátil para Linux

## Desarrollo local (opcional)
Si instalas Flutter localmente:
```bash
flutter create --platforms=android,linux,windows --org com.fleond --project-name retrotape .
python3 .github/scripts/configure_platforms.py
flutter pub get
flutter run
```
