// Downloads must hand over a real file before they say so.
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:krietas/data/exports/export_service.dart';
import 'package:krietas/data/exports/pdf.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';

import 'helpers.dart';

/// Checks that every object really starts where the PDF index says it does.
String _checked(Uint8List bytes) {
  final text = latin1.decode(bytes);
  expect(text, startsWith('%PDF-1.4'));
  expect(text.trimRight(), endsWith('%%EOF'));
  final start = int.parse(
    RegExp(r'startxref\n(\d+)').firstMatch(text)!.group(1)!,
  );
  expect(text.substring(start), startsWith('xref'));
  final offsets = RegExp(r'(\d{10}) 00000 n').allMatches(text).toList();
  for (final (i, m) in offsets.indexed) {
    expect(
      text.substring(int.parse(m.group(1)!)),
      startsWith('${i + 1} 0 obj'),
    );
  }
  for (final m in RegExp(r'/Length (\d+) >>\nstream\n').allMatches(text)) {
    expect(
      text.substring(m.end + int.parse(m.group(1)!)),
      startsWith('\nendstream'),
    );
  }
  return text;
}

void main() {
  setUpAll(loadFonts);

  test('PDF keeps special characters and splits long lists', () {
    final text = _checked(
      writePdf(
        title: 'A (b) \\ c',
        subtitle: 'Mum’s − 5%',
        rows: [for (var i = 0; i < 70; i++) ('Row $i', 'TSH $i')],
      ),
    );
    expect(text, contains(r'A \(b\) \\ c'));
    expect(text, contains('Mum\x92s - 5%'));
    expect('/Type /Page '.allMatches(text).length, 3);
    expect(text, contains('Row 69'));
    _checked(writePdf(title: 'Empty', subtitle: '', rows: const []));
  });

  for (final (role, route, button, said, inside) in [
    (Role.admin, '/a/transactions', 'Download', 'Downloaded', 'Azania Foods'),
    (
      Role.creator,
      '/c/earnings',
      'Download statement',
      'Statement saved',
      'Earnings statement',
    ),
    (
      Role.creator,
      '/c/withdrawals',
      'Download statement',
      'Statement saved',
      'Withdrawals statement',
    ),
    (
      Role.brand,
      '/b/billing',
      'Download statement',
      'Statement saved',
      'Billing statement',
    ),
  ]) {
    testWidgets('$route writes a PDF', (t) async {
      final files = FixtureExports();
      final r = Robot(t);
      await r.open(role, route, exports: files);
      await r.tap(button);
      final (name, type, bytes) = files.saved.single;
      expect(name, endsWith('.pdf'));
      expect(type, 'application/pdf');
      expect(_checked(bytes), contains(inside));
      r.sees(said);
      await r.close();
    });

    testWidgets('$route stays quiet when closed and honest when it fails', (
      t,
    ) async {
      final r = Robot(t);
      await r.open(role, route, exports: FixtureExports(answer: false));
      await r.tap(button);
      expect(find.text(said), findsNothing);
      await r.close();
      await r.open(role, route, exports: FixtureExports(fails: true));
      await r.tap(button);
      expect(find.text(said), findsNothing);
      r.sees('Could not save the file');
      await r.close();
    });
  }

  testWidgets('admin receipt PDF belongs to the selected transaction', (
    t,
  ) async {
    final files = FixtureExports();
    final r = Robot(t);
    await r.open(Role.admin, '/a/transactions', exports: files);
    await r.tap('Azania Foods');
    await r.tap('Receipt');
    await r.tap('Download PDF');
    final text = _checked(files.saved.single.$3);
    expect(text, contains('Azania Foods'));
    expect(text, contains('Paid by'));
    r.sees('Receipt saved');
    await r.close();
  });

  testWidgets('work download hands over the submitted photo', (t) async {
    final files = FixtureExports();
    final r = Robot(t);
    await r.open(
      Role.brand,
      '/b/deliverables/ramadan-jovination',
      exports: files,
    );
    await t.runAsync(() async {
      await r.tap('Download');
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await r.settle();
    expect(files.saved.single.$3, isNotEmpty);
    r.sees('Downloaded');
    await r.close();
  });

  testWidgets('backup codes are saved as a PDF', (t) async {
    final files = FixtureExports();
    final r = Robot(t);
    await r.open(Role.creator, '/c/settings', exports: files);
    GoRouter.of(
      t.element(find.byType(KPage)),
    ).push('/c/settings/backup-codes', extra: ['4821-7730', '9914-0265']);
    await r.settle();
    await r.tap('Download codes');
    expect(files.saved.single.$1, 'krietas-backup-codes.pdf');
    r.sees('Codes saved');
    await r.close();
  });

  testWidgets('the device service sends safe names over the channel', (
    t,
  ) async {
    const channel = MethodChannel('krietas/files');
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      c,
    ) async {
      calls.add(c);
      return c.method == 'export' ? true : null;
    });
    const service = DeviceExportService();
    expect(await service.save('a/b.pdf', 'x', Uint8List(1)), isTrue);
    expect(await service.share('c.pdf', 'x', Uint8List(1)), isFalse);
    expect((calls.first.arguments as Map)['name'], 'a-b.pdf');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
  });
}
