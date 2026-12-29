// Signs in through the real screens against a running test API and checks that
// the phone keeps the sign-in:
// flutter test integration_test/api_test.dart -d <device>
//     --dart-define=KRIETAS_TEST_API=http://127.0.0.1:8765/api/v1
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/data/api/api_client.dart';
import 'package:krietas/data/api/api_repositories.dart';
import 'package:krietas/data/api/token_store.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:material_ui/material_ui.dart';

import '../test/flows/helpers.dart';

const _api = String.fromEnvironment('KRIETAS_TEST_API');

void main() {
  if (_api.isEmpty) return;
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  Robot.onDevice = true;

  // Like a start of the app: everything is read from the phone again.
  Future<ApiRepositories> start(
    WidgetTester t,
    MemorySettings settings,
    String route,
  ) async {
    final data = ApiRepositories(
      ApiClient(Uri.parse(_api), await DeviceTokenStore.open()),
    );
    await t.pumpWidget(
      KrietasApp(
        key: UniqueKey(),
        settings: settings,
        repositories: data,
        start: route,
        uploads: FixtureUploads(),
        exports: FixtureExports(),
        previews: FixturePreviews(),
      ),
    );
    return data;
  }

  Future<void> wait(WidgetTester t, String text) async {
    final f = find.textContaining(text);
    for (var i = 0; i < 100 && f.evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(f, findsWidgets, reason: 'expected "$text": ${Robot(t).words()}');
  }

  tearDownAll(() async => (await DeviceTokenStore.open()).save(null));

  for (final (who, role, sees, page, there) in [
    ('neema', Role.creator, 'Azania', '/c/earn', 'Your videos'),
    ('brand', Role.brand, 'Neema Kweka', '/b/campaigns', 'Rooftop dinner'),
    ('admin', Role.admin, 'Home', '/a/users', 'Neema Kweka'),
  ]) {
    testWidgets('$who signs in, stays signed in and signs out', (t) async {
      await (await DeviceTokenStore.open()).save(null);
      final r = Robot(t);
      final settings = MemorySettings(null);
      await start(t, settings, '/login');
      await wait(t, 'Welcome back');
      await r.settle();
      await r.type('$who@example.com');
      await r.tap('Send OTP');
      await wait(t, 'Enter code');
      await r.settle();
      await t.enterText(find.byType(EditableText).last, '1234');
      await wait(t, sees);
      expect(settings.role, role);
      await r.close();

      // The next start needs no code.
      expect((await DeviceTokenStore.open()).tokens, isNotNull);
      final data = await start(t, settings, page);
      await wait(t, there);
      await data.signOut();
      expect((await DeviceTokenStore.open()).tokens, isNull);
      await r.close();
    }, timeout: const Timeout(Duration(minutes: 2)));
  }

  testWidgets('the store survives odd values', (t) async {
    const channel = MethodChannel('krietas/secrets');
    await channel.invokeMethod<void>('write', 'é ✓ ${'x' * 4000}\nb');
    expect((await DeviceTokenStore.open()).tokens?.access, startsWith('é ✓'));
    await channel.invokeMethod<void>('delete');
    await channel.invokeMethod<void>('delete');
    expect(await channel.invokeMethod<String>('read') ?? '', isEmpty);
  });
}
