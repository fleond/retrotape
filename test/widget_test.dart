import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retrotape/main.dart';
import 'package:retrotape/models/audio_item.dart';
import 'package:retrotape/models/cassette_skin.dart';
import 'package:retrotape/models/equalizer_model.dart';
import 'package:retrotape/models/folder_tree.dart';
import 'package:retrotape/models/lyrics_model.dart';
import 'package:retrotape/screens/deck_screen.dart';
import 'package:retrotape/screens/karaoke_screen.dart';
import 'package:retrotape/screens/walkman_screen.dart';
import 'package:retrotape/services/audio_controller.dart';
import 'package:retrotape/services/library_scanner.dart';
import 'package:retrotape/services/lyrics_service.dart';
import 'package:retrotape/services/radio_browser_service.dart';
import 'package:retrotape/services/storage_service.dart';
import 'package:retrotape/services/translation_service.dart';
import 'package:retrotape/widgets/cassette_painter.dart';
import 'package:retrotape/widgets/cassette_photo_layers.dart';
import 'package:retrotape/widgets/synced_lyrics_view.dart';
import 'package:retrotape/widgets/transport_deck.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'RetroTape deck renders VU PEAK bay, Sony CFS-1000 piano keys, and toggles Dark/Light mode',
      (WidgetTester tester) async {
    await tester.pumpWidget(const RetroTapeApp(enableAudioEngine: false));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('PEAK'), findsOneWidget);
    expect(find.text('▶ PLAY'), findsOneWidget);
    expect(find.text('■ STOP'), findsOneWidget);
    expect(find.text('CINTAS'), findsOneWidget);

    // Toggle to Light mode via top control bar button
    final themeToggle = find.byIcon(Icons.light_mode_rounded);
    expect(themeToggle, findsOneWidget);
    await tester.tap(themeToggle);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byIcon(Icons.dark_mode_rounded), findsOneWidget);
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

  test('CassetteSkin includes 1986 Maxell lineup plus iconic realistic vintage skins',
      () {
    expect(CassetteSkin.presets.length, 16);
    final maxellCount = CassetteSkin.presets
        .where((s) => s.name.toLowerCase().contains('maxell'))
        .length;
    expect(maxellCount, 6);
    expect(CassetteSkin.byId('maxell_xliis_86').typeBadge, 'XLII-S 90');
    expect(CassetteSkin.byId('maxell_mx_86').typeBadge, 'MX 90');
    expect(CassetteSkin.byId('basf_lh_84').name, 'BASF LH extra I \'84');
    expect(CassetteSkin.byId('sony_c60_clear').isTranslucent, isTrue);
    expect(
      CassetteSkin.byId('crystal_ice_92').labelStyle,
      CassetteLabelStyle.crystalClear,
    );
    expect(CassetteSkin.byId('olive_racing_79').hasDiagonalStripes, isTrue);
    for (final skin in CassetteSkin.presets) {
      expect(skin.photoSpec, isNotNull, reason: '${skin.id} must have photoSpec');
      expect(skin.photoSpec!.assetPath, startsWith('assets/cassettes/'));
    }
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
      rawSyncedLyrics:
          '[00:15.00] Holy diver\n[00:18.50] You\'ve been down too long',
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

  test('AudioController lock-screen lyrics defaults ON and toggles cleanly',
      () async {
    final ctrl = AudioController(enableAudioEngine: false);
    addTearDown(ctrl.dispose);

    expect(ctrl.lockScreenLyrics, isTrue);
    await ctrl.toggleLockScreenLyrics();
    expect(ctrl.lockScreenLyrics, isFalse);
    await ctrl.toggleLockScreenLyrics();
    expect(ctrl.lockScreenLyrics, isTrue);

    // Background / foreground lifecycle transitions stay safe
    ctrl.setAppInForeground(false);
    ctrl.setAppInForeground(true);
  });

  test('AudioController persists last played track, shuffle & repeat across restarts',
      () async {
    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 'trk_1',
        title: 'Track One',
        subtitle: 'Artist A',
        uri: '/music/01.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 'trk_2',
        title: 'Track Two',
        subtitle: 'Artist B',
        uri: '/music/02.mp3',
        isStream: false,
      ),
    ];
    await storage.saveLocalTracks(tracks);

    final ctrl1 = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl1.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await ctrl1.playItem(tracks[1], playSfx: false);
    await ctrl1.toggleShuffle();

    // Pause-only must never resume an already paused deck on AudioFocus loss
    await ctrl1.pauseOnly(playSfx: false);
    expect(ctrl1.isPlaying, isFalse);
    await ctrl1.pauseOnly(playSfx: false);
    expect(ctrl1.isPlaying, isFalse);

    // Simulate saved playback position right before app closes
    await storage.saveLastPositionMs(42000);

    // Reopen app: second controller should restore Track Two at 42s & shuffle=true
    final ctrl2 = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl2.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(ctrl2.currentItem?.id, 'trk_2');
    expect(ctrl2.position.inMilliseconds, 42000);
    expect(ctrl2.shuffle, isTrue);
  });

  test('EqualizerSettings builds Windows/Android-safe libmpv filters and detects filter errors',
      () async {
    const flat = EqualizerSettings();
    expect(flat.buildMpvAudioFilter(), isEmpty);
    expect(flat.preampGainMultiplier, 1.0);

    final rock = EqualizerSettings(
      enabled: true,
      presetId: 'rock',
      bands: EqualizerPreset.byId('rock')!.gains,
      preampDb: 1.5,
      warmTapeMode: true,
      normalizeLoudness: true,
    );
    final af = rock.buildMpvAudioFilter();
    expect(af, startsWith('format=floatp,lavfi=['));
    expect(af, contains('equalizer=f=31:t=q:w=1.41:g=4.5'));
    expect(af, contains('equalizer=f=95:t=q:w=0.9:g=2.4'));
    expect(af, contains('equalizer=f=10000:t=q:w=0.7:g=-2.2'));
    // Must NEVER emit stripped FFmpeg filters that fail in media_kit_libs_audio on Windows
    expect(af, isNot(contains('volume=')));
    expect(af, isNot(contains('bass=')));
    expect(af, isNot(contains('treble=')));
    expect(af, isNot(contains('dynaudnorm=')));
    expect(rock.preampGainMultiplier, closeTo(1.1885, 0.01));

    // Verify self-healing filter error detector
    expect(
      AudioController.isAudioFilterError('Audio filter initialized failed!'),
      isTrue,
    );
    expect(
      AudioController.isAudioFilterError("AVFilterGraph: No such filter: 'bass'"),
      isTrue,
    );
    expect(
      AudioController.isAudioFilterError('Network timeout'),
      isFalse,
    );

    final ctrl = AudioController(enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await ctrl.selectEqualizerPreset('metal');
    expect(ctrl.equalizer.enabled, isTrue);
    expect(ctrl.equalizer.presetId, 'metal');

    ctrl.setSleepTimer(const Duration(minutes: 15));
    expect(ctrl.isSleepTimerActive, isTrue);
    expect(ctrl.sleepTimerRemaining?.inMinutes, 15);
    ctrl.cancelSleepTimer();
    expect(ctrl.isSleepTimerActive, isFalse);
  });

  test('AudioItem formats duration and prefers real ID3 album over folder', () {
    const item = AudioItem(
      id: 'id3_1',
      title: 'Hallowed Be Thy Name',
      subtitle: 'Iron Maiden · The Number of the Beast · 1982',
      uri: '/music/maiden/08.flac',
      isStream: false,
      artist: 'Iron Maiden',
      album: 'The Number of the Beast',
      folder: 'maiden',
      trackNumber: 8,
      year: 1982,
      durationMs: 431000,
    );
    expect(item.displayAlbum, 'The Number of the Beast');
    expect(item.formattedDuration, '07:11');

    final roundTrip = AudioItem.fromJson(item.toJson());
    expect(roundTrip.album, 'The Number of the Beast');
    expect(roundTrip.trackNumber, 8);
    expect(roundTrip.year, 1982);
    expect(roundTrip.durationMs, 431000);
  });

  test('Mixtapes (Side A/B), Favorites, and Up-Next Queue work end-to-end',
      () async {
    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 't1',
        title: 'Side A Song',
        subtitle: 'Band A',
        uri: '/music/a.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 't2',
        title: 'Side B Song',
        subtitle: 'Band B',
        uri: '/music/b.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 't3',
        title: 'Queued Song',
        subtitle: 'Band C',
        uri: '/music/c.mp3',
        isStream: false,
      ),
    ];
    await storage.saveLocalTracks(tracks);

    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    // Favorites
    await ctrl.toggleFavorite('t2');
    expect(ctrl.isFavorite('t2'), isTrue);
    expect(ctrl.favoriteTracks.length, 1);

    // Mixtape with Side A and Side B
    final mix = await ctrl.createMixtape(
      name: 'Roadtrip 86',
      skinId: 'maxell_xliis_86',
      sideATrackIds: ['t1'],
      sideBTrackIds: ['t2'],
    );
    await ctrl.playMixtape(mix, sideB: false);
    expect(ctrl.currentItem?.id, 't1');
    expect(ctrl.isSideB, isFalse);
    expect(ctrl.currentSkin.id, 'maxell_xliis_86');

    // Flipping cassette switches to real Side B track!
    await ctrl.flipSide();
    expect(ctrl.isSideB, isTrue);
    expect(ctrl.currentItem?.id, 't2');

    // Up-Next queue takes precedence on nextTrack()
    ctrl.enqueueNext(tracks[2]);
    expect(ctrl.upNextQueue.length, 1);
    await ctrl.nextTrack();
    expect(ctrl.currentItem?.id, 't3');
    expect(ctrl.upNextQueue, isEmpty);
  });

  test('RadioBrowserStation parses API payload and infers genre cleanly', () {
    final station = RadioBrowserStation.fromJson({
      'stationuuid': 'abc-123',
      'name': 'Heavy Metal Thunder FM',
      'url_resolved': 'https://stream.example.com/metal.mp3',
      'country': 'Germany',
      'tags': 'heavy metal,thrash,rock',
      'codec': 'mp3',
      'bitrate': 192,
      'votes': 950,
    });
    expect(station.name, 'Heavy Metal Thunder FM');
    expect(station.inferredGenre, 'Metal');
    expect(station.subtitle, contains('Germany'));
    expect(station.subtitle, contains('MP3 192kbps'));
  });

  testWidgets('KaraokeScreen renders fullscreen karaoke controls cleanly',
      (WidgetTester tester) async {
    final ctrl = AudioController(enableAudioEngine: false);
    addTearDown(ctrl.dispose);

    await tester.pumpWidget(
      MaterialApp(home: KaraokeScreen(controller: ctrl)),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('A-'), findsOneWidget);
    expect(find.text('A+'), findsOneWidget);
  });

  test('Gapless, Crossfade, continuous REW/FF scrub & LRCLIB duration scoring',
      () async {
    final ctrl = AudioController(enableAudioEngine: false);
    addTearDown(ctrl.dispose);

    expect(ctrl.gaplessEnabled, isTrue);
    expect(ctrl.crossfadeSeconds, 0);
    await ctrl.toggleGapless();
    expect(ctrl.gaplessEnabled, isFalse);
    await ctrl.setCrossfadeSeconds(4);
    expect(ctrl.crossfadeSeconds, 4);

    // Duration-aware LRCLIB candidate scoring
    const item = AudioItem(
      id: 'trk_len',
      title: 'Fear of the Dark',
      subtitle: 'Iron Maiden',
      uri: '/music/fear.mp3',
      isStream: false,
      artist: 'Iron Maiden',
      durationMs: 438000,
    );
    final best = LyricsService.pickBestMatchForItem(item, const [
      LyricsData(
        trackName: 'Fear of the Dark',
        artistName: 'Iron Maiden',
        durationSeconds: 200,
        plainLyrics: 'Short acoustic cover',
      ),
      LyricsData(
        trackName: 'Fear of the Dark',
        artistName: 'Iron Maiden',
        durationSeconds: 439,
        rawSyncedLyrics: '[00:10.00] I am a man who walks alone',
        syncedLines: [
          LyricLine(
            timestamp: Duration(seconds: 10),
            text: 'I am a man who walks alone',
          ),
        ],
      ),
    ]);
    expect(best, isNotNull);
    expect(best!.hasSynced, isTrue);
    expect(best.durationSeconds, 439);
  });

  test('TranslationService aligns 1-to-1 lines and LyricsData caches Spanish translation',
      () {
    final aligned = TranslationService.alignTranslatedLines(
      const ['End of passion play', 'Crumbling away'],
      'Fin del juego de pasión\nDesmoronándose',
    );
    expect(aligned, ['Fin del juego de pasión', 'Desmoronándose']);

    final data = LyricsData(
      trackName: 'Master of Puppets',
      artistName: 'Metallica',
      rawSyncedLyrics: '[00:12.50] End of passion play\n[00:16.00] Crumbling away',
      syncedLines: LyricsData.parseLrc(
        '[00:12.50] End of passion play\n[00:16.00] Crumbling away',
      ),
      translatedTitle: 'Maestro de Marionetas',
      translatedSyncedLines: aligned,
    );

    expect(data.hasTranslation, isTrue);
    expect(data.translatedLineAt(0), 'Fin del juego de pasión');
    expect(data.translatedLineAt(1), 'Desmoronándose');

    final restored = LyricsData.fromJson(data.toJson());
    expect(restored.hasTranslation, isTrue);
    expect(restored.translatedTitle, 'Maestro de Marionetas');
    expect(restored.translatedLineAt(1), 'Desmoronándose');
  });

  testWidgets(
      'SyncedLyricsView keeps highlighted line centered in middle of viewport even with tall bilingual lines',
      (WidgetTester tester) async {
    int activeIdx = 0;
    String layoutSig = 'normal';
    late StateSetter rebuild;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 500,
            child: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return SyncedLyricsView(
                  trackKey: 'long_song',
                  lineCount: 50,
                  activeIndex: activeIdx,
                  layoutSignature: layoutSig,
                  accentColor: Colors.amber,
                  surfaceColor: Colors.black,
                  borderColor: Colors.grey,
                  itemBuilder: (context, idx, isCurrent, isPast, onSeek) {
                    // Variable tall heights (simulating wrapped bilingual lyrics)
                    final extraHeight = (idx % 3 == 0) ? 95.0 : 70.0;
                    return Container(
                      key: ValueKey('lyric_row_$idx'),
                      height: layoutSig == 'bilingual'
                          ? extraHeight + 45.0
                          : extraHeight,
                      alignment: Alignment.center,
                      child: Text('Line $idx'),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final viewportRect = tester.getRect(find.byType(SyncedLyricsView));
    final viewportCenterY = viewportRect.center.dy;

    // Advance deep into the song (line 35) where hardcoded height guesses drifted off-screen
    rebuild(() => activeIdx = 35);
    await tester.pumpAndSettle();

    final line35Rect = tester.getRect(find.byKey(const ValueKey('lyric_row_35')));
    expect(
      (line35Rect.center.dy - viewportCenterY).abs(),
      lessThan(20.0),
    );

    // Switch to taller bilingual layout: line 35 must stay centered in viewport
    rebuild(() => layoutSig = 'bilingual');
    await tester.pumpAndSettle();

    final line35BilingualRect =
        tester.getRect(find.byKey(const ValueKey('lyric_row_35')));
    expect(
      (line35BilingualRect.center.dy - viewportCenterY).abs(),
      lessThan(20.0),
    );

    // Advance to the very last line (49): still centered and visible on screen
    rebuild(() => activeIdx = 49);
    await tester.pumpAndSettle();

    final line49Rect = tester.getRect(find.byKey(const ValueKey('lyric_row_49')));
    expect(
      (line49Rect.center.dy - viewportCenterY).abs(),
      lessThan(24.0),
    );
  });

  testWidgets(
      'Windows 1280x720 desktop layout keeps Sony CFS-1000 Prev/Next transport keys visible without scrolling',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 'desk_1',
        title: 'First Song',
        subtitle: 'Band One',
        uri: '/music/01.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 'desk_2',
        title: 'Second Song',
        subtitle: 'Band Two',
        uri: '/music/02.mp3',
        isStream: false,
      ),
    ];
    await tester.runAsync(() => storage.saveLocalTracks(tracks));

    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await ctrl.playItem(tracks[0], playSfx: false);
    });

    await tester.pumpWidget(MaterialApp(home: DeckScreen(controller: ctrl)));
    await tester.pump(const Duration(milliseconds: 120));

    // TransportDeck must be completely visible inside 720px height with zero scroll
    final transportRect = tester.getRect(find.byType(TransportDeck));
    expect(transportRect.top, greaterThan(0));
    expect(transportRect.bottom, lessThanOrEqualTo(720.0));

    expect(find.text('⏮ PREV'), findsOneWidget);
    expect(find.text('⏭ NEXT'), findsOneWidget);

    // Tap big NEXT piano key -> advances to Second Song
    await tester.tap(find.byIcon(Icons.skip_next_rounded));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctrl.currentItem?.id, 'desk_2');

    // Tap big PREV piano key -> returns to First Song
    await tester.tap(find.byIcon(Icons.skip_previous_rounded));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(ctrl.currentItem?.id, 'desk_1');
  });

  testWidgets('Photorealistic CassettePainter renders all 16 skins cleanly',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final skin in CassetteSkin.presets)
                  SizedBox(
                    width: 340,
                    height: 215,
                    child: CustomPaint(
                      painter: CassettePainter(
                        skin: skin,
                        title: 'No Need To Argue',
                        subtitle: 'The Cranberries · MTV Unplugged',
                        isSideB: skin.id == 'sony_c60_clear',
                        isStream: false,
                        progress: 0.42,
                        leftReelAngle: 0.5,
                        rightReelAngle: 1.4,
                        isPlaying: true,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(CustomPaint), findsWidgets);
  });

  test('Selected cassette skin persists across track changes even when tracks have preferredSkinId',
      () async {
    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 'sk_1',
        title: 'Song A',
        subtitle: 'Artist A',
        uri: '/music/a.mp3',
        isStream: false,
        preferredSkinId: 'maxell_chrome',
      ),
      AudioItem(
        id: 'sk_2',
        title: 'Song B',
        subtitle: 'Artist B',
        uri: '/music/b.mp3',
        isStream: false,
        preferredSkinId: 'tdk_classic',
      ),
    ];
    await storage.saveLocalTracks(tracks);

    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await ctrl.selectSkin(CassetteSkin.byId('sony_c60_clear'));
    expect(ctrl.currentSkin.id, 'sony_c60_clear');

    await ctrl.playItem(tracks[0], playSfx: false);
    expect(ctrl.currentSkin.id, 'sony_c60_clear');

    await ctrl.nextTrack();
    expect(ctrl.currentItem?.id, 'sk_2');
    expect(ctrl.currentSkin.id, 'sony_c60_clear');
  });

  testWidgets('CassetteSkinThumbnail renders photorealistic 3-layer stack cleanly',
      (WidgetTester tester) async {
    final skin = CassetteSkin.byId('sony_c60_clear');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 320,
            child: CassetteSkinThumbnail(
              skin: skin,
              title: 'No Need To Argue',
              subtitle: 'The Cranberries',
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
  });

  test('playShuffledLibrary enables shuffle and starts a local track for Android Auto',
      () async {
    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 'sh_1',
        title: 'Track 1',
        subtitle: 'Band 1',
        uri: '/music/1.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 'sh_2',
        title: 'Track 2',
        subtitle: 'Band 2',
        uri: '/music/2.mp3',
        isStream: false,
      ),
    ];
    await storage.saveLocalTracks(tracks);

    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(ctrl.shuffle, isFalse);
    await ctrl.playShuffledLibrary(playSfx: false);
    expect(ctrl.shuffle, isTrue);
    expect(ctrl.currentItem, isNotNull);
    expect(['sh_1', 'sh_2'], contains(ctrl.currentItem!.id));
  });

  test('FolderTreeNode builds nested folders, accent-insensitive search & folder playback scope',
      () async {
    const tracks = [
      AudioItem(
        id: 'f1',
        title: 'Canción del Rock',
        subtitle: 'Banda A',
        artist: 'Banda A',
        folder: 'Queen',
        uri: r'D:\GDrive\Music\Rock\Queen\01.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 'f2',
        title: 'Bohemian Rhapsody',
        subtitle: 'Queen',
        artist: 'Queen',
        folder: 'Queen',
        uri: r'D:\GDrive\Music\Rock\Queen\02.mp3',
        isStream: false,
      ),
      AudioItem(
        id: 'f3',
        title: 'Master of Puppets',
        subtitle: 'Metallica',
        artist: 'Metallica',
        folder: 'Metallica',
        uri: r'D:\GDrive\Music\Metal\Metallica\01.mp3',
        isStream: false,
      ),
    ];

    expect(trackMatchesQuery(tracks[0], 'cancion rock'), isTrue);
    expect(trackMatchesQuery(tracks[0], 'queen cancion'), isTrue);
    expect(trackMatchesQuery(tracks[0], 'metallica'), isFalse);

    final root = FolderTreeNode.build(
      tracks: tracks,
      rootFolders: const [r'D:\GDrive\Music'],
    );
    expect(root.name, 'Music');
    expect(root.subfolders.map((s) => s.name).toList(), ['Metal', 'Rock']);

    final queenNode = root.findByPath(const ['Rock', 'Queen']);
    expect(queenNode, isNotNull);
    expect(queenNode!.totalTrackCount, 2);

    // Scoped folder playback keeps nextTrack inside Queen folder only
    final storage = StorageService();
    await storage.saveLocalTracks(tracks);
    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    await ctrl.playFolderTracks(
      folderLabel: 'Queen',
      tracks: queenNode.allTracksRecursive,
      playSfx: false,
    );
    expect(ctrl.activeFolderLabel, 'Queen');
    expect(ctrl.currentItem?.id, 'f1');
    await ctrl.nextTrack();
    expect(ctrl.currentItem?.id, 'f2');
    await ctrl.nextTrack();
    expect(ctrl.currentItem?.id, 'f1'); // Wraps inside Queen folder, never jumps to Metallica!
  });

  testWidgets('Space key does not trigger play/pause while typing in library search box',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final storage = StorageService();
    const tracks = [
      AudioItem(
        id: 'sp_1',
        title: 'Whole Lotta Love',
        subtitle: 'Tina Turner',
        uri: '/music/01.mp3',
        isStream: false,
      ),
    ];
    await tester.runAsync(() => storage.saveLocalTracks(tracks));
    final ctrl = AudioController(storage: storage, enableAudioEngine: false);
    addTearDown(ctrl.dispose);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );

    await tester.pumpWidget(MaterialApp(home: DeckScreen(controller: ctrl)));
    await tester.pump(const Duration(milliseconds: 120));

    expect(ctrl.isPlaying, isFalse);
    final searchField = find.byType(TextField).first;
    await tester.tap(searchField);
    await tester.pump();

    // Pressing Space while focused inside TextField must NOT start playback!
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump(const Duration(milliseconds: 80));
    expect(ctrl.isPlaying, isFalse);

    // Battery optimization status & background lifecycle stay safe in tests
    expect(ctrl.ignoringBatteryOptimizations, isTrue);
    await ctrl.refreshBatteryOptimizationStatus();
    ctrl.setAppInForeground(false);
    ctrl.setAppInForeground(true);
  });
}
