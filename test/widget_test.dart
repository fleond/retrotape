import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrotape/main.dart';
import 'package:retrotape/models/audio_item.dart';
import 'package:retrotape/models/cassette_skin.dart';
import 'package:retrotape/models/lyrics_model.dart';
import 'package:retrotape/screens/walkman_screen.dart';
import 'package:retrotape/services/audio_controller.dart';
import 'package:retrotape/services/library_scanner.dart';
import 'package:retrotape/services/lyrics_service.dart';
import 'package:retrotape/services/retro_audio_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RetroTape deck renders title, Walkman, Lyrics, VU and transport',
      (WidgetTester tester) async {
    await tester.pumpWidget(const RetroTapeApp(enableAudioEngine: false));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('RETROTAPE'), findsOneWidget);
    expect(find.text('WALKMAN'), findsOneWidget);
    expect(find.text('STEREO VU METER'), findsOneWidget);
    expect(find.text('LETRAS'), findsAtLeastNWidgets(1));
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('STOP'), findsAtLeastNWidgets(1));
    expect(find.text('EJECT'), findsOneWidget);
  });

  testWidgets('WalkmanScreen renders WM-EX610 chassis and controls cleanly',
      (WidgetTester tester) async {
    final ctrl = AudioController(enableAudioEngine: false);
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(home: WalkmanScreen(controller: ctrl)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('WALKMAN'), findsOneWidget);
    expect(find.text('WM-EX610'), findsOneWidget);
    expect(find.text('REW'), findsOneWidget);
    expect(find.text('FF'), findsOneWidget);
  });

  test('CassetteSkin includes full 1986 Maxell lineup plus classic eras', () {
    expect(CassetteSkin.presets.length, 11);
    final maxellCount = CassetteSkin.presets
        .where((s) => s.name.toLowerCase().contains('maxell'))
        .length;
    expect(maxellCount, 6);
    expect(CassetteSkin.byId('maxell_xliis_86').typeBadge, 'XLII-S 90');
    expect(CassetteSkin.byId('maxell_mx_86').typeBadge, 'MX 90');
    expect(CassetteSkin.byId('basf_chrome_79').typeBadge, 'CrO2 90');
    expect(CassetteSkin.byId('unknown_id').id, CassetteSkin.presets.first.id);
  });

  test('Default radio stations include dedicated Rock and Metal channels', () {
    final metal =
        AudioItem.defaultStations.where((s) => s.genre == 'Metal').toList();
    final rock =
        AudioItem.defaultStations.where((s) => s.genre == 'Rock').toList();
    expect(metal.length, greaterThanOrEqualTo(5));
    expect(rock.length, greaterThanOrEqualTo(5));
  });

  test('Android Auto handler exposes browsable library and Rock/Metal folders',
      () async {
    final handler = RetroTapeAudioHandler();
    final rootItems = await handler.getChildren(AudioService.browsableRootId);
    expect(rootItems.length, 4);
    expect(rootItems.map((m) => m.title), contains('Radios Metal'));
    expect(rootItems.map((m) => m.title), contains('Radios Rock'));

    final metalItems = await handler.getChildren('retrotape_folder_metal');
    expect(metalItems.length, greaterThanOrEqualTo(5));
    expect(metalItems.every((m) => m.playable == true), isTrue);
  });

  test('LyricsService saves and reloads cached lyrics for songs', () async {
    final service = LyricsService();
    const track = AudioItem(
      id: 'track_1',
      title: 'Holy Diver',
      subtitle: 'Dio',
      uri: '',
      isStream: true,
    );
    const lyrics = LyricsData(
      trackName: 'Holy Diver',
      artistName: 'Dio',
      rawSyncedLyrics: '[00:15.00] Holy diver\n[00:18.50] You\'ve been down too long',
      syncedLines: [],
      source: 'LRCLIB',
    );
    final res = await service.saveLyricsForItem(track, lyrics);
    expect(res.savedToCache, isTrue);

    final loaded = await service.loadCachedLyricsForItem(track);
    expect(loaded, isNotNull);
    expect(loaded!.hasSynced, isTrue);
    expect(loaded.syncedLines.length, 2);
  });

  test('LyricsData parses LRC timestamps including multi-tag lines', () {
    const sampleLrc = '''
[00:12.50] End of passion play
[00:16.00][01:02.25] Master of puppets I'm pulling your strings
[00:21.75] Twisting your mind and smashing your dreams
''';
    final parsed = LyricsData.parseLrc(sampleLrc);
    expect(parsed.length, 4);
    expect(parsed[0].text, 'End of passion play');
    expect(parsed[0].timestamp, const Duration(seconds: 12, milliseconds: 500));
    expect(
      parsed[3].timestamp,
      const Duration(minutes: 1, seconds: 2, milliseconds: 250),
    );

    final data = LyricsData(
      trackName: 'Master of Puppets',
      artistName: 'Metallica',
      syncedLines: parsed,
    );
    expect(data.activeIndexAt(const Duration(seconds: 10)), -1);
    expect(data.activeIndexAt(const Duration(seconds: 13)), 0);
    expect(data.activeIndexAt(const Duration(seconds: 17)), 1);
    expect(
      data.activeIndexAt(
        const Duration(seconds: 15, milliseconds: 700),
        offset: const Duration(milliseconds: 500),
      ),
      1,
    );
  });

  test('LibraryScanner parses nested track paths cleanly', () {
    final item = LibraryScanner.parseAudioFilePath(
      '/storage/emulated/0/Music/Metallica/Master of Puppets/02 - Metallica - Master of Puppets.mp3',
    );
    expect(item.title, 'Master of Puppets');
    expect(item.artist, 'Metallica');
    expect(item.folder, 'Master of Puppets');
    expect(item.isStream, isFalse);
  });
}
