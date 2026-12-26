import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'screens/deck_screen.dart';
import 'services/audio_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  runApp(const RetroTapeApp());
}

class RetroTapeApp extends StatefulWidget {
  final bool enableAudioEngine;

  const RetroTapeApp({
    super.key,
    this.enableAudioEngine = true,
  });

  @override
  State<RetroTapeApp> createState() => _RetroTapeAppState();
}

class _RetroTapeAppState extends State<RetroTapeApp>
    with WidgetsBindingObserver {
  late final AudioController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AudioController(
      enableAudioEngine: widget.enableAudioEngine,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _controller.setAppInForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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
