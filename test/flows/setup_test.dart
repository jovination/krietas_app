import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/features/setup/view_models/setup_view_model.dart';
import 'package:krietas/ui/features/setup/views/setup_views.dart';
import 'package:krietas/ui/features/socials/view_models/socials_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

/// Refuses what the server refuses, and keeps what was done.
class _Data extends SampleRepositories {
  _Data({this.before}) : super(delay: Duration.zero);

  final SignInStep? before;
  final done = <String>[];
  bool taken = false;

  @override
  Future<SignInStep?> resume() async => before;

  @override
  Future<void> editOwner(Role role, Person Function(Person) update) async {
    if (taken) throw const ApiException('That username is already taken.');
    await super.editOwner(role, update);
    done.add('profile');
  }

  @override
  Future<void> submitVerification(Account account) async {
    await super.submitVerification(account);
    done.add('identity');
  }

  @override
  Future<void> finishSetup() async => done.add('finish');
}

/// The phone's camera. Answers with [says] and gives [photo].
List<List<double>> _camera(WidgetTester t, {String says = 'ready'}) {
  final taken = <List<double>>[];
  final messenger = t.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
    call,
  ) async {
    if (call.method != 'create') return null;
    final id = (call.arguments as Map)['id'] as int;
    final channel = MethodChannel('krietas/camera/$id');
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'capture') {
        taken.add(List<double>.from(call.arguments as List));
        return Uint8List.fromList([1, 2, 3]);
      }
      await messenger.handlePlatformMessage(
        channel.name,
        channel.codec.encodeMethodCall(MethodCall(says)),
        (_) {},
      );
      return null;
    });
    return id;
  });
  addTearDown(
    () =>
        messenger.setMockMethodCallHandler(SystemChannels.platform_views, null),
  );
  return taken;
}

String _at(WidgetTester t) =>
    GoRouter.of(t.element(find.byType(Scaffold).last)).state.uri.toString();

void main() {
  setUpAll(loadFonts);

  testWidgets('a taken username is told on the page that asks for it', (
    t,
  ) async {
    final data = _Data()..taken = true, r = Robot(t);
    await r.open(null, '/setup/profile', data: data);
    await r.tap('Continue');
    r.sees('Your profile');
    data.taken = false;
    await r.tap('Continue');
    r.sees('Connect your socials');
    expect(data.done, ['profile']);
    await r.close();
  });

  testWidgets(
    'the ID is scanned, waits for two socials and then finishes setup',
    (t) async {
      final taken = _camera(t);
      final data = _Data(), r = Robot(t);
      await r.open(
        null,
        '/setup/identity',
        data: data,
        uploads: FixtureUploads(),
      );
      await r.type('Fresh Person');
      await r.type('19851213123450000112', field: 1);
      await r.type('+255 612 345 678', field: 2);
      await r.tap('Scan your card');
      r.sees('Fit your card in the frame');
      await r.tap('Paper');
      r.sees('Fit your document in the frame');
      await r.tap('Card');
      await r.tap('Take photo');
      expect(taken, hasLength(1));
      final [x, y, w, h] = taken.single;
      final page = t.view.physicalSize / t.view.devicePixelRatio;
      expect(x + w / 2, closeTo(.5, .001));
      expect(y, greaterThan(0));
      expect(y + h, lessThan(1));
      expect(w * page.width / (h * page.height), closeTo(1.586, .01));
      await r.tap('Done');
      r.sees('document.jpg');

      // The server wants two accounts, so the button waits for them.
      await r.tap('Finish setup');
      expect(data.done, isEmpty);
      r.sees('0 of 2 connected');
      await r.tap('Connect your socials first');
      final socials = t
          .element(find.byType(SetupIdentityView))
          .read<SocialsViewModel>();
      await t.runAsync(() async {
        for (final p in [Platform.instagram, Platform.tiktok]) {
          socials.type(p, 'fresh');
          await socials.connect(p);
        }
      });
      await r.settle();
      await r.tap('Done');
      r.misses('Connect your socials first');
      await r.tap('Finish setup');
      expect(data.done, ['identity', 'finish']);
      r.sees('You’re ready');
      await r.close();
    },
  );

  testWidgets('the scan page offers a file when the camera is not allowed', (
    t,
  ) async {
    _camera(t, says: 'denied');
    final r = Robot(t), files = FixtureUploads(['mock-id.pdf']);
    await r.open(null, '/setup/identity', uploads: files);
    await r.tap('Scan your card');
    r.sees('Krietas can’t use your camera. Allow it in your phone’s settings.');
    await r.tap('Choose from phone');
    await r.tap('Done');
    expect(files.requests, [FileUse.document]);
    r.sees('mock-id.pdf');
    await r.close();
  });

  testWidgets('closing the camera keeps the page as it was', (t) async {
    _camera(t);
    final r = Robot(t), files = FixtureUploads();
    await r.open(null, '/setup/identity', uploads: files);
    await r.tap('Scan your card');
    await r.tap('Close');
    expect(files.requests, isEmpty);
    r.sees('Choose a file');
    await r.close();
  });

  testWidgets('finishing later still completes the account', (t) async {
    final data = _Data(), r = Robot(t);
    await r.open(null, '/setup/identity', data: data);
    await r.tap('Finish later');
    expect(data.done, ['finish']);
    r.sees('Verify your identity before you withdraw.');
    await r.close();
  });

  for (final (before, to) in [
    (const NeedsSetup(), '/setup/role'),
    (const SignedIn(Role.creator), '/c'),
    (null, '/welcome'),
  ]) {
    testWidgets('opening the app after closing it leads to $to', (t) async {
      final r = Robot(t);
      await r.open(null, '/', data: _Data(before: before));
      await t.pump(const Duration(milliseconds: 1200));
      await r.settle();
      expect(_at(t), to);
      await r.close();
    });
  }

  test('someone who comes back finds what they filled in', () {
    final vm = SetupViewModel(sample: false)
      ..fill(
        const Person(
          id: '1',
          name: 'Fresh',
          handle: '@fresh',
          photo: 'https://a.test/me.png',
          city: 'Arusha, Tanzania',
          portfolio: [Work('https://a.test/1.png', ''), Work('', '')],
        ),
      );
    expect(vm.username, 'fresh');
    expect(vm.photo, 'https://a.test/me.png');
    expect(vm.location, 'Arusha, Tanzania');
    expect(vm.portfolio, ['https://a.test/1.png']);
    // A new brand has only the name of the person who signed up.
    vm.fill(
      const Person(
        id: '1',
        name: 'Fresh',
        handle: '',
        photo: '',
        isBrand: true,
      ),
    );
    expect(vm.company, '');
  });
}
