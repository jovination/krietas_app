import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:krietas/ui/features/sign_in/views/sign_in_view.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('finds the code in what was copied', () {
    expect(codeIn('1234', 4), '1234');
    expect(codeIn(' 12 34\n', 4), '1234');
    expect(codeIn('Your Krietas code is 4821. Expires in 10 min', 4), '4821');
    expect(codeIn('123 456', 6), '123456');
    expect(codeIn('12345', 4), isNull);
    expect(codeIn('hello', 4), isNull);
  });

  Future<List<String>> show(WidgetTester t, int length, String copied) async {
    t.view
      ..physicalSize = const Size(320, 700)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async =>
          call.method == 'Clipboard.getData' ? {'text': copied} : null,
    );
    addTearDown(
      () => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final said = <String>[];
    var code = '9';
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 34),
              child: StatefulBuilder(
                builder: (_, set) => CodeBoxes(length, code, (v) {
                  said.add(v);
                  set(() => code = v);
                }),
              ),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('Paste code'));
    await t.pump(const Duration(seconds: 1));
    return said;
  }

  for (final length in [4, 6]) {
    testWidgets('$length digits are pasted over a half typed code', (t) async {
      final copied = '123456'.substring(0, length);
      expect(await show(t, length, 'Code: $copied'), [copied]);
      expect(find.text('$length'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pump(const Duration(seconds: 5));
    });
  }

  testWidgets('says so when no code was copied', (t) async {
    expect(await show(t, 4, 'hello'), isEmpty);
    expect(find.text('Copy your 4-digit code first'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });
}
