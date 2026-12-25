import 'dart:io';
import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'screens/deck_screen.dart';
import 'services/audio_controller.dart';
import 'services/retro_audio_handler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();

  RetroTapeAudioHandler? audioHandler;
  String? audioServiceError;
  if (!kIsWeb && Platform.isAndroid) {
    try {
      audioHandler = await AudioService.init(
        builder: () => RetroTapeAudioHandler(),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'com.fleond.retrotape.playback.v2',
          androidNotificationChannelName: 'Reproducción RetroTape',
          androidNotificationChannelDescription:
              'Controles de reproducción en notificaciones, isla y pantalla bloqueada',
          androidNotificationIcon: 'drawable/ic_stat_cassette',
          androidNotificationOngoing: true,
          androidStopForegroundOnPause: true,
          androidNotificationClickStartsActivity: true,
          androidShowNotificationBadge: true,
        ),
      );
    } catch (e) {
      audioHandler = null;
      audioServiceError = 'AudioService: $e';
    }
  }

  runApp(
    RetroTapeApp(
      audioHandler: audioHandler,
      initialWarning: audioServiceError,
    ),
  );
}

class RetroTapeApp extends StatefulWidget {
  final bool enableAudioEngine;
  final RetroTapeAudioHandler? audioHandler;
  final String? initialWarning;

  const RetroTapeApp({
    super.key,
    this.enableAudioEngine = true,
    this.audioHandler,
    this.initialWarning,
  });

  @override
  State<RetroTapeApp> createState() => _RetroTapeAppState();
}

class _RetroTapeAppState extends State<RetroTapeApp> {
  late final AudioController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AudioController(
      audioHandler: widget.audioHandler,
      enableAudioEngine: widget.enableAudioEngine,
      initialStatusMessage: widget.initialWarning,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RetroTape',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D0F13),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFFF5B942),
          secondary: Color(0xFF28D17C),
          surface: Color(0xFF171A21),
        ),
      ),
      home: DeckScreen(controller: _controller),
    );
  }
}
