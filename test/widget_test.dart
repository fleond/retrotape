import 'package:flutter_test/flutter_test.dart';
import 'package:retrotape/main.dart';
import 'package:retrotape/models/cassette_skin.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('RetroTape deck renders title, VU meter, and transport buttons',
      (WidgetTester tester) async {
    await tester.pumpWidget(const RetroTapeApp(enableAudioEngine: false));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('RETROTAPE'), findsOneWidget);
    expect(find.text('STEREO VU METER'), findsOneWidget);
    expect(find.text('PLAY'), findsOneWidget);
    expect(find.text('STOP'), findsAtLeastNWidgets(1));
    expect(find.text('EJECT'), findsOneWidget);
  });

  test('CassetteSkin exposes 4 retro presets and resolves by id', () {
    expect(CassetteSkin.presets.length, 4);
    expect(CassetteSkin.byId('synthwave_neon').typeBadge, 'FX-90');
    expect(CassetteSkin.byId('unknown_id').id, CassetteSkin.presets.first.id);
  });
}
