// Posts and portfolio videos play inside the app.
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/public_website.dart';
import 'package:krietas/domain/use_cases/post_link.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/core/widgets/player_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  test('every kind of post link finds its own player', () {
    for (final (link, player) in [
      (
        'https://www.instagram.com/reel/DAbc_12-x/?igsh=1',
        'https://www.instagram.com/p/DAbc_12-x/?l=1',
      ),
      (
        'https://www.instagram.com/some.one/p/DAbc123/',
        'https://www.instagram.com/p/DAbc123/?l=1',
      ),
      (
        'https://www.tiktok.com/@a.b/video/7301234567890123456?x=1',
        'https://www.tiktok.com/@a.b/video/7301234567890123456',
      ),
      for (final y in [
        'https://www.youtube.com/watch?v=dQw4w9WgXcQ&t=3',
        'https://youtu.be/dQw4w9WgXcQ',
        'youtube.com/shorts/dQw4w9WgXcQ',
      ])
        (
          y,
          'https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ?autoplay=1&playsinline=1&rel=0&fs=0&controls=0&disablekb=1&iv_load_policy=3&enablejsapi=1&origin=https%3A%2F%2Fkrietas.com',
        ),
    ]) {
      expect('${PostLink.of(link)?.player}', player, reason: link);
    }
  });

  test('other pages are not taken for posts', () {
    for (final link in [
      '',
      'https://www.instagram.com/someone/',
      'https://www.tiktok.com/@someone',
      'https://www.youtube.com/@someone',
      'https://notinstagram.com/p/DAbc123/',
      'https://instagram.com.evil.test/p/DAbc123/',
      'javascript:alert(1)',
    ]) {
      expect(playsHere(link), isFalse, reason: link);
    }
    expect(playsHere('https://krietas.com/uploads/a.mp4'), isTrue);
    expect(playsHere('https://krietas.com/uploads/a.pdf'), isFalse);
  });

  test('the same post is found under different links', () {
    expect(
      PostLink.same(
        'https://www.instagram.com/reel/DAbc123/?igsh=1',
        'https://instagram.com/p/DAbc123/',
      ),
      isTrue,
    );
    expect(PostLink.same('https://a.test/1', 'https://a.test/2'), isFalse);
  });

  test('a file address cannot add code to the player page', () {
    final page = playerPage('https://a.test/"><script>x</script>.mp4');
    expect(page, isNot(contains('<script>x')));
  });

  testWidgets('a post opens in the app and never in the browser', (t) async {
    final made = <Object?>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (call) async {
        if (call.method == 'create') {
          made.add((call.arguments as Map)['viewType']);
          return 1;
        }
        return null;
      },
    );
    final left = <Uri>[];
    await t.pumpWidget(
      Provider<OpenWebsite>.value(
        value: (uri) async {
          left.add(uri);
          return true;
        },
        child: MaterialApp(
          theme: AppTheme.of(Brightness.light),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () => openPost(
                      context,
                      'https://www.tiktok.com/@a/video/7301234567890123456',
                    ),
                    child: const Text('post'),
                  ),
                  TextButton(
                    onPressed: () => openPost(context, 'https://example.com'),
                    child: const Text('page'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('post'));
    // The spinner never settles.
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(PostPlayer), findsOneWidget);
    expect(find.textContaining('TikTok'), findsNothing);
    expect(made, ['krietas/player']);
    expect(left, isEmpty);
    await t.tap(find.bySemanticsLabel('Close'));
    await t.pumpAndSettle();
    expect(find.byType(PostPlayer), findsNothing);
    await t.tap(find.text('page'));
    await t.pumpAndSettle();
    expect(left, [Uri.parse('https://example.com')]);
  });

  testWidgets('photos fill the screen and the dots follow a swipe', (t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: const Scaffold(
          body: PhotoPages([Photos.alice, Photos.reach, Photos.limeCase]),
        ),
      ),
    );
    await t.pump();
    expect(find.bySemanticsLabel('Photo 1 of 3'), findsOneWidget);
    double wide(int i) => t.getSize(find.byType(AnimatedContainer).at(i)).width;
    expect([wide(0), wide(1), wide(2)], [18, 6, 6]);
    await t.fling(find.byType(PageView), const Offset(-500, 0), 1500);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect([wide(0), wide(1), wide(2)], [6, 18, 6]);
  });

  testWidgets('our own controls show the time and seek', (t) async {
    double? to;
    var taps = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: PlayerControls(
            playing: true,
            now: 65,
            length: 130,
            onToggle: () => taps++,
            onSeek: (p) => to = p,
          ),
        ),
      ),
    );
    // While it plays there is only the video and the way back.
    expect(find.byType(Track), findsNothing);
    expect(find.bySemanticsLabel('Close'), findsOneWidget);
    await t.tapAt(const Offset(400, 200));
    await t.pumpAndSettle();
    expect(find.text('1:05'), findsOneWidget);
    expect(find.text('2:10'), findsOneWidget);
    expect(find.bySemanticsLabel('Close'), findsOneWidget);
    await t.tapAt(t.getCenter(find.byType(Track)));
    expect(to, closeTo(.5, .01));
    expect(taps, 0);
    await t.tap(find.bySemanticsLabel('Pause'));
    expect(taps, 1);
    // They leave by themselves.
    await t.pump(PlayerControls.stay);
    await t.pumpAndSettle();
    expect(find.byType(Track), findsNothing);
  });

  testWidgets('one touch shows the seek bar, the next one hides it', (t) async {
    final playing = ValueNotifier(false), started = ValueNotifier(false);
    var toggles = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: ListenableBuilder(
            listenable: Listenable.merge([playing, started]),
            builder: (_, _) => PlayerControls(
              playing: playing.value,
              shown: started.value,
              now: 1,
              length: 9,
              onToggle: () {
                toggles++;
                playing.value = !playing.value;
              },
              onSeek: (_) {},
            ),
          ),
        ),
      ),
    );
    Future<void> touch() async {
      await t.tapAt(const Offset(400, 120));
      await t.pumpAndSettle();
    }

    final bar = find.byType(Track);
    // Loading, then the first moment before it plays: nothing stands there.
    started.value = true;
    await t.pumpAndSettle();
    expect(bar, findsNothing);
    playing.value = true;
    await t.pumpAndSettle();
    expect(bar, findsNothing);
    await touch();
    expect(bar, findsOneWidget);
    await touch();
    expect(bar, findsNothing);
    // Paused: they stay as long as nobody touches the screen.
    await touch();
    await t.tap(find.bySemanticsLabel('Pause'));
    await t.pump();
    await t.pump(PlayerControls.stay * 2);
    await t.pumpAndSettle();
    expect(bar, findsOneWidget);
    await touch();
    expect(bar, findsNothing);
    expect(toggles, 1, reason: 'touching the screen must not start the video');
    await touch();
    expect(bar, findsOneWidget);
    // And they leave after it plays again.
    await t.tap(find.bySemanticsLabel('Play'));
    await t.pump();
    await t.pump(PlayerControls.stay);
    await t.pumpAndSettle();
    expect(bar, findsNothing);
  });
}
