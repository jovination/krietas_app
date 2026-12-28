import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/admin.dart';
import 'package:krietas/domain/models/models.dart';

import 'helpers.dart';

void main() => reportOutcomeChecks();

void reportOutcomeChecks() {
  testWidgets(
    'Close report opens an outcome sheet and repeating its position cannot dismiss the report',
    (t) async {
      final data = SampleRepositories(delay: Duration.zero);
      final r = Robot(t);
      await r.open(Role.admin, '/a/reports', data: data);
      final semantics = t.ensureSemantics();

      final row = find.bySemanticsLabel(
        RegExp('^Case Bar, Asked to pay outside Krietas'),
      );
      expect(row, findsWidgets);
      expect(t.getSemantics(row.first).label, isNot(contains('Today')));
      semantics.dispose();
      await r.tap('Case Bar');
      final position = t.getCenter(find.text('Close report'));
      await t.tapAt(position);
      await r.settle();
      r.sees('How does this end?');
      expect(
        (await data.reports()).firstWhere((x) => x.name == 'Case Bar').stage,
        ReportStage.open,
      );
      await t.pump(const Duration(milliseconds: 2300));
      await t.tapAt(position);
      await r.settle();
      expect(
        (await data.reports()).firstWhere((x) => x.name == 'Case Bar').stage,
        ReportStage.open,
      );
      await r.close();
    },
  );
  for (final resolve in [true, false]) {
    testWidgets('Explicit report outcome saves once (resolve $resolve)', (
      t,
    ) async {
      final data = SampleRepositories(delay: Duration.zero);
      final r = Robot(t);
      await r.open(Role.admin, '/a/reports', data: data);
      await r.tap('Case Bar');
      await r.tap('Close report');
      if (resolve) {
        await r.type('Reviewed mock evidence.');
        final button = find.text('Mark as resolved');
        await t.tap(button);
        await t.tapAt(t.getCenter(button));
      } else {
        await r.tap('Dismiss, nothing wrong');
        await r.tap('Cancel');
        expect(
          (await data.reports()).firstWhere((x) => x.name == 'Case Bar').stage,
          ReportStage.open,
        );
        await r.tap('Close report');
        await r.tap('Dismiss, nothing wrong');
        await r.tap('Dismiss report');
      }
      await r.settle();
      final report = (await data.reports()).firstWhere(
        (x) => x.name == 'Case Bar',
      );
      expect(
        report.stage,
        resolve ? ReportStage.resolved : ReportStage.dismissed,
      );
      if (resolve) expect(report.outcome, 'Reviewed mock evidence.');
      await r.close();
    });
  }
}
