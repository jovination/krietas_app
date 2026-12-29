import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:krietas/ui/core/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a long brief is cut and opens with a tap', (t) async {
    Text brief() => t.widget(find.textContaining('Film a quiet'));
    await t.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(Brightness.light),
        home: Scaffold(body: LongText('Film a quiet morning. ' * 12, r(14))),
      ),
    );
    expect(brief().maxLines, 3);
    await t.tap(find.text('Read more'));
    await t.pumpAndSettle();
    expect(brief().maxLines, isNull);
    expect(find.text('Show less'), findsOneWidget);
  });
}
