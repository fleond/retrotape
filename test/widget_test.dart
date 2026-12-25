import 'package:flutter_test/flutter_test.dart';
import 'package:retrotape/main.dart';
import 'package:retrotape/models/audio_item.dart';
import 'package:retrotape/models/cassette_skin.dart';
import 'package:retrotape/models/lyrics_model.dart';
import 'package:retrotape/services/library_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RetroTape deck renders title, VU meter, lyrics and transport',
      (WidgetTester tester) async {
    await tester.pumpWidget(const RetroTapeApp(enableAudioEngine: false));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('RETROTAPE'), findsOneWidget);
    expect(find.text('STEREO VU METER'), findsOneWidget);
    expect(find.text('LETRAS'), findsAtLeastNWidgets(1));
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('STOP'), findsAtLeastNWidgets(1));
    expect(find.text('EJECT'), findsOneWidget);
  });

  test('CassetteSkin exposes 4 retro presets and resolves by id', () {
    expect(CassetteSkin.presets.length, 4);
    expect(CassetteSkin.byId('synthwave_neon').typeBadge, 'FX-90');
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
    expect(parsed[3].timestamp, const Duration(minutes: 1, seconds: 2, milliseconds: 250));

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
