import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/session.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/widgets/glass_lens.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  adminNavigationFlows();

  testWidgets(
    'compact Admin bar keeps all four targets accessible with large text',
    (t) async {
      final repo = _UnreadCounts()..unread = 125;
      final session = Session(MemorySettings(Role.admin), repo, repo);
      addTearDown(session.dispose);
      await t.pumpWidget(
        ChangeNotifierProvider.value(
          value: session,
          child: MaterialApp(
            theme: AppTheme.of(Brightness.light),
            home: Center(
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(320, 640),
                  textScaler: TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: const NavBar(role: Role.admin, index: 0),
              ),
            ),
          ),
        ),
      );
      await t.pump();
      final chat = _control('Chats, 125 unread');
      expect(t.getSemantics(chat).label, 'Chats, 125 unread');
      expect(_inside(find.text('99+')), findsOneWidget);
      final nodes = _inside(find.byType(Tap));
      expect(nodes, findsNWidgets(4));
      for (final e in nodes.evaluate()) {
        final rect = t.getRect(find.byWidget(e.widget));
        expect(rect.width, greaterThanOrEqualTo(55));
        expect(t.getRect(_bar).contains(rect.center), isTrue);
      }
      expect(t.takeException(), isNull);
    },
  );
}

class _UnreadCounts extends SampleRepositories {
  _UnreadCounts() : super(delay: Duration.zero);
  int unread = 7;

  @override
  Future<Counts> counts(Role role) async => Counts(chats: unread);

  void clearUnread() {
    unread = 0;
    changed();
  }
}

final _bar = find.byType(NavBar);
Finder _inside(Finder child) => find.descendant(of: _bar, matching: child);
Finder _control(String name) =>
    _inside(find.byWidgetPredicate((w) => w is Tap && w.label == name));

void _layout(
  WidgetTester t, {
  required bool chatsSelected,
  required int unread,
}) {
  final chatLabel = unread == 0 ? 'Chats' : 'Chats, $unread unread';
  final chat = _control(chatLabel), home = _control('Home');
  final shield = _control('Verification reviews'),
      profile = _control('Profile, platform settings');
  final root = t.getRect(_bar);
  final a = t.getRect(chat),
      b = t.getRect(home),
      c = t.getRect(shield),
      d = t.getRect(profile);
  expect(root.height, closeTo(90, .05));
  expect(a.left - root.left, closeTo(11, .05));
  expect(root.right - d.right, closeTo(11, .05));
  expect(c.left - b.right, closeTo(1, .05));
  expect(b.left - a.right, closeTo(d.left - c.right, .05));
  expect(a.width, closeTo(chatsSelected ? 104 : 55, 1));
  expect(b.width, closeTo(chatsSelected ? 55 : 104, 1));
  for (final circle in [c, d]) {
    expect(circle.width, closeTo(55, .05));
    expect(circle.height, closeTo(55, .05));
    expect(circle.center.dy, closeTo(root.center.dy, .05));
  }
  expect(t.widget<GlassLens>(_inside(find.byType(GlassLens))).radius, 90);
  final reviewsButton = t.widget<RoundBtn>(
    _inside(
      find.byWidgetPredicate(
        (w) => w is RoundBtn && w.icon == KIcons.shieldTick,
      ),
    ),
  );
  expect(reviewsButton.bg, Brand.green);
  expect(reviewsButton.fg, Colors.black);
  final surface = t.widget<Container>(
    _inside(
      find.byWidgetPredicate(
        (w) => w is Container && w.color == const Color(0x1AFFFFFF),
      ),
    ),
  );
  expect(surface.padding, const EdgeInsets.symmetric(horizontal: 11));
  expect(t.widget<Tap>(chat).selected, chatsSelected);
  expect(t.widget<Tap>(home).selected, !chatsSelected);
  expect(t.getSemantics(chat).label, chatLabel);
  final icons = t.widgetList<KIcon>(_inside(find.byType(KIcon))).toList();
  expect(icons.map((i) => i.icon), [
    chatsSelected ? KIcons.chatRoundDotsFill : KIcons.chatRoundDots,
    KIcons.homeSmile2Fill,
    KIcons.shieldTick,
    KIcons.profile,
  ]);
  expect(icons.map((i) => i.size), [26, 26, 24, 26]);
  final badge = _inside(find.text('$unread'));
  if (unread == 0) {
    expect(badge, findsNothing);
  } else {
    final disc = find.ancestor(
      of: badge,
      matching: find.byWidgetPredicate(
        (w) =>
            w is Container &&
            w.constraints?.maxWidth == 20 &&
            w.constraints?.maxHeight == 20,
      ),
    );
    expect(t.getRect(disc).right - a.right, closeTo(2, .05));
    expect(t.getRect(disc).top - a.top, closeTo(-3, .05));
  }
}

void adminNavigationFlows() {
  testWidgets(
    'Admin Home and Chats keep their groups, selected states, shortcuts and live badge',
    (t) async {
      final repo = _UnreadCounts();
      final r = Robot(t);
      await r.open(Role.admin, '/a', data: repo);
      _layout(t, chatsSelected: false, unread: 7);
      await r.tap('Profile, platform settings');
      r.sees('Platform settings');
      expect(_bar, findsNothing);
      await r.tap('My settings');
      r.sees('Krietas team');
      await r.tap('Back');
      await t.drag(
        find.byType(Scrollable).hitTestable().last,
        const Offset(0, 1200),
      );
      await r.settle();
      expect(find.text('Platform settings'), findsOneWidget, reason: r.words());
      await r.tap('Back');
      _layout(t, chatsSelected: false, unread: 7);
      await r.tap('Chats, 7 unread');
      _layout(t, chatsSelected: true, unread: 7);
      await r.tap('Verification reviews');
      r.sees('Verifications');
      r.sees('Waiting for review');
      expect(_bar, findsNothing);
      await r.tap('Back');
      _layout(t, chatsSelected: true, unread: 7);
      repo.clearUnread();
      await r.settle();
      _layout(t, chatsSelected: true, unread: 0);
      await r.tap('Home');
      _layout(t, chatsSelected: false, unread: 0);
      await r.close();
    },
  );
}
