import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/core/widgets/glass_lens.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Finder _tap(String label) =>
    find.byWidgetPredicate((w) => w is Tap && w.label == label);
Finder _inside(Finder outer, Type type) =>
    find.descendant(of: outer, matching: find.byType(type));

void main() {
  setUpAll(loadFonts);
  glassButtonFlows();
  testWidgets(
    'glass reads the backdrop, clips the bevel and leaves its content sharp',
    (t) async {
      final key = GlobalKey();
      Future<List<int>> sample({
        required bool lens,
        required Color background,
      }) async {
        await t.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: RepaintBoundary(
                key: key,
                child: SizedBox(
                  width: 160,
                  height: 64,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Positioned.fill(child: ColoredBox(color: background)),
                      const Positioned(
                        left: 29,
                        top: 0,
                        bottom: 0,
                        width: 10,
                        child: ColoredBox(color: Colors.white),
                      ),
                      Glass.photo(
                        width: 140,
                        height: 44,
                        lens: lens,
                        radius: 22,
                        line: Colors.transparent,
                        child: const Center(
                          child: SizedBox.square(
                            dimension: 8,
                            child: ColoredBox(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        final bytes = await t.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          try {
            return (await image.toByteData())!.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        });
        return bytes!;
      }

      final blur = await sample(lens: false, background: Colors.black);
      final lens = await sample(lens: true, background: Colors.black);
      final changedBackdrop = await sample(lens: true, background: Colors.blue);
      int at(int x, int y) => (y * 160 + x) * 4;
      expect(lens[at(80, 32)], 255);
      expect(lens[at(80, 32) + 2], 255);
      expect(lens[at(55, 32) + 2], lessThan(changedBackdrop[at(55, 32) + 2]));
      expect(lens[at(1, 1)], blur[at(1, 1)]);
      expect(lens[at(11, 11)], blur[at(11, 11)]);
      // Inside the bevel but clear of the painted, one-point edge light.
      expect([
        for (var x = 36; x < 80; x++) lens[at(x, 12)] - blur[at(x, 12)],
      ], contains(predicate<int>((delta) => delta != 0)));
    },
  );
  testWidgets(
    'dark theme keeps the icon readable and loading and disabled buttons omit the lens',
    (t) async {
      await t.pumpWidget(
        MaterialApp(
          theme: AppTheme.of(Brightness.dark),
          home: Column(
            children: [
              RoundBtn(KIcons.chevronLeft, () {}, label: 'Back', glass: true),
              const Btn(
                'Unavailable',
                null,
                kind: BtnKind.glass,
                enabled: false,
              ),
              const Skeleton(
                active: true,
                child: Glass.photo(lens: true, child: Text('Loading')),
              ),
            ],
          ),
        ),
      );
      final back = _tap('Back');
      final ctx = t.element(back);
      expect(ctx.k, Palette.dark);
      expect(t.widget<KIcon>(_inside(back, KIcon)).color, Palette.dark.ink);
      expect(find.byType(GlassLens), findsOneWidget);
      expect(_inside(_tap('Unavailable'), GlassLens), findsNothing);
      expect(_inside(find.byType(Skeleton), GlassLens), findsNothing);
    },
  );
}

void glassButtonFlows() {
  test('every glass part is made by the shared glass widget', () {
    final blurs = [
      for (final f in Directory('lib').listSync(recursive: true))
        if (f is File &&
            f.path.endsWith('.dart') &&
            f.readAsStringSync().contains('BackdropFilter('))
          f.path,
    ];
    expect(blurs, ['lib/ui/core/widgets/glass_lens.dart']);
  });
  testWidgets('each kind of glass has the colours of the design', (t) async {
    const label = Glass.label(child: SizedBox());
    const panel = Glass.panel(child: SizedBox());
    const button = Glass.photo(child: SizedBox());
    expect(
      [button.color, button.line],
      [const Color(0x52000000), Colors.transparent],
    );
    expect(
      [label.color, label.line],
      [const Color(0x59000000), const Color(0x38FFFFFF)],
    );
    expect(
      [panel.color, panel.line],
      [const Color(0x73000000), Colors.transparent],
    );
    for (final role in [Role.creator, Role.brand, Role.admin]) {
      final r = Robot(t);
      await r.open(role, switch (role) {
        Role.creator => '/c',
        Role.brand => '/b',
        _ => '/a',
      });
      final bar = t.widget<Glass>(_inside(find.byType(NavBar), Glass).first);
      expect([bar.color, bar.radius], [Brand.glassBar, 45]);
      await r.close();
    }
  });
  testWidgets(
    'Hire again keeps the inside stroke and opens the selected creator',
    (t) async {
      final r = Robot(t);
      await r.open(Role.brand, '/b/hired');
      final button = _tap('Hire Jovination again');
      final surface = _inside(button, Glass);
      final glass = t.widget<Glass>(surface);
      expect(
        [glass.radius, glass.color, glass.line],
        [22, Brand.glassBadge, Brand.glassBadgeLine],
      );
      expect(t.getSize(button).height, 44);
      expect(_inside(button, GlassLens), findsOneWidget);
      await t.tap(button);
      await r.settle();
      r.sees('Hire Jovination again');
      r.sees('Send invite');
      await r.close();
    },
  );
  testWidgets(
    'campaign close has its lens, while the action buttons share the bar lens',
    (t) async {
      final r = Robot(t);
      await r.open(Role.creator, '/c/campaigns/ocean/story');
      final close = _tap('Close');
      expect(t.getSize(close), const Size.square(48));
      final surface = t.widget<Glass>(_inside(close, Glass));
      expect(
        [surface.color, surface.line],
        [Brand.glassOnPhoto, Colors.transparent],
      );
      expect(_inside(close, GlassLens), findsOneWidget);
      final price = find.textContaining('TSH');
      expect(
        find.ancestor(of: price, matching: find.byType(Tap)),
        findsNothing,
      );
      for (final label in ['Not for me', 'Share', 'See brief']) {
        final action = _tap(label);
        expect(_inside(action, GlassLens), findsNothing);
        expect(
          find.ancestor(of: action, matching: find.byType(GlassLens)),
          findsOneWidget,
        );
        if (label != 'See brief') expect(t.getSize(action), const Size(72, 60));
      }
      await r.tap('Share');
      r.sees('Copy link');
      await r.close();
    },
  );
  testWidgets(
    'Alice profile keeps invite solid and both message and share interactive',
    (t) async {
      final r = Robot(t);
      await r.open(Role.brand, '/people/alice');
      expect(_inside(_tap('Invite'), GlassLens), findsNothing);
      expect(_inside(_tap('Message'), GlassLens), findsOneWidget);
      expect(_inside(_tap('Share'), GlassLens), findsOneWidget);
      final router = GoRouter.of(t.element(_tap('Message')));
      await r.tap('Share');
      r.sees('Copy link');
      Navigator.of(t.element(find.text('Copy link'))).pop();
      await r.settle();
      await r.tap('Message');
      expect(router.state.uri.path, '/b/chats/alice');
      await r.close();
    },
  );
  testWidgets(
    'Admin Write email keeps themed glass Back and a solid send button',
    (t) async {
      final r = Robot(t);
      await r.open(Role.admin, '/a/email');
      await r.tap('Write an email');
      final back = _tap('Back').hitTestable();
      final ctx = t.element(back);
      expect(t.getSize(back), const Size.square(48));
      expect(ctx.k.glass, const Color(0x99FFFFFF));
      expect(ctx.k.glassLine, const Color(0x12000000));
      expect(_inside(back, GlassLens), findsOneWidget);
      final router = GoRouter.of(ctx);
      final send = find.byWidgetPredicate(
        (w) => w is Btn && w.label.contains('Send'),
      );
      expect(send, findsOneWidget);
      expect(_inside(send, GlassLens), findsNothing);
      await t.tap(back);
      await r.settle();
      expect(router.state.uri.path, '/a/email');
      await r.close();
    },
  );
}
