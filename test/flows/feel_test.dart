import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/sign_in/views/sign_in_view.dart';
import 'package:krietas/ui/features/welcome/views/intro_view.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);

  /// What the finger felt since the last look.
  List<String> Function() feel(WidgetTester t) {
    final felt = <String>[];
    final m = t.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add('${call.arguments}'.split('.').last);
      }
      return null;
    });
    addTearDown(
      () => m.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return () {
      final now = [...felt];
      felt.clear();
      return now;
    };
  }

  // Real time passes, as touches close together are left out.
  Future<void> rest(WidgetTester t) async {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 80)),
    );
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
  }

  Widget app(Widget child) =>
      MaterialApp(theme: AppTheme.of(Brightness.light), home: child);

  testWidgets('onboarding: a swipe ticks once, the button is felt once', (
    t,
  ) async {
    final felt = feel(t);
    await t.pumpWidget(app(const IntroView()));
    await t.tap(find.text('Get Started'));
    await rest(t);
    expect(find.text('Continue'), findsOneWidget);
    expect(felt(), ['mediumImpact']);
    await t.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await rest(t);
    expect(felt(), ['selectionClick']);
  });

  testWidgets('a code ticks for each digit and warns when it is wrong', (
    t,
  ) async {
    final felt = feel(t);
    var code = '', wrong = false;
    late StateSetter set;
    await t.pumpWidget(
      app(
        Scaffold(
          body: StatefulBuilder(
            builder: (context, s) {
              set = s;
              return CodeBoxes(4, code, wrong: wrong, (v) => s(() => code = v));
            },
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), '1');
    await rest(t);
    await t.enterText(find.byType(TextField), '12');
    await rest(t);
    expect(felt(), ['selectionClick', 'selectionClick']);
    await t.enterText(find.byType(TextField), '1');
    await rest(t);
    expect(felt(), isEmpty);
    set(() => wrong = true);
    await rest(t);
    expect(felt(), ['warningNotification']);
  });

  testWidgets('a stronger button is felt more', (t) async {
    final felt = feel(t);
    await t.pumpWidget(
      app(
        Scaffold(
          body: Column(
            children: [
              Btn('Pay', () {}),
              Btn('Not now', () {}, kind: BtnKind.outline),
              Btn('Delete', () {}, kind: BtnKind.danger),
              SmallBtn('Copy', Feel.light),
            ],
          ),
        ),
      ),
    );
    await rest(t);
    for (final (label, touch) in [
      ('Pay', 'lightImpact'),
      ('Not now', 'selectionClick'),
      ('Delete', 'mediumImpact'),
      // Its own touch is enough.
      ('Copy', 'lightImpact'),
    ]) {
      await t.tap(find.text(label));
      await rest(t);
      expect(felt(), [touch], reason: label);
    }
  });
}
