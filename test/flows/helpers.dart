import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/app.dart';
import 'package:krietas/app/public_website.dart';
import 'package:krietas/data/exports/export_service.dart';
import 'package:krietas/data/previews/file_preview_service.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

class MemorySettings implements SettingsRepository {
  MemorySettings(this.role);
  @override
  Role? role;
  @override
  bool seenIntro = true;
  @override
  String theme = 'light';
  @override
  bool pushOff = false;
  @override
  Future<void> setPushOff(bool off) async => pushOff = off;
  @override
  Future<void> setRole(Role? r) async => role = r;
  @override
  Future<void> setSeenIntro() async {}
  @override
  Future<void> setTheme(String t) async => theme = t;
}

Future<void> loadFonts() async {
  final inter = FontLoader('Inter')
    ..addFont(rootBundle.load('assets/fonts/Inter-Variable.ttf'));
  await inter.load();
}

/// Drives the app like a person would, by the words on the screen.
class Robot {
  Robot(this.t);

  final WidgetTester t;

  /// True on a real phone or simulator, which has its own screen size.
  static bool onDevice = false;

  Future<void> open(
    Role? role,
    String route, {
    SampleRepositories? data,
    UploadService? uploads,
    ExportService? exports,
    FilePreviewService? previews,
    OpenWebsite openWebsite = openInBrowser,
    bool wait = true,
    String theme = 'light',
  }) async {
    if (!onDevice) _phone();
    await t.pumpWidget(
      KrietasApp(
        settings: MemorySettings(role)..theme = theme,
        repositories: data ?? SampleRepositories(delay: Duration.zero),
        start: route,
        openWebsite: openWebsite,
        uploads: uploads ?? FixtureUploads(),
        exports: exports ?? FixtureExports(),
        previews: previews ?? FixturePreviews(),
      ),
    );
    if (wait) {
      await settle();
    } else {
      await t.pump();
    }
  }

  void _phone() {
    t.view
      ..physicalSize = const Size(402, 874)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(top: 62, bottom: 34)
      ..viewPadding = const FakeViewPadding(top: 62, bottom: 34);
    addTearDown(t.view.reset);
  }

  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// Everything written on the screen, to understand a failing test.
  String words() => t
      .widgetList<Text>(find.byType(Text))
      .map((x) => x.data ?? x.textSpan?.toPlainText())
      .join(' | ');

  Future<void> tap(String text, {bool last = false}) async {
    if (last) {
      final list = find.byType(Scrollable).hitTestable().last;
      await t.drag(list, const Offset(0, -3000));
      await settle();
    }
    var f = find.text(text).hitTestable();
    if (f.evaluate().isEmpty) {
      f = find
          .byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == text,
          )
          .hitTestable();
    }
    if (f.evaluate().isEmpty) {
      await t.scrollUntilVisible(
        find.text(text),
        200,
        scrollable: find.byType(Scrollable).hitTestable().last,
      );
      await settle();
      f = find.text(text).hitTestable();
    }
    await t.tap(f.last);
    await settle();
  }

  Future<void> type(String text, {int field = 0}) async {
    await t.enterText(find.byType(EditableText).at(field), text);
    await settle();
    // The keyboard of a real phone covers half the page.
    if (onDevice) {
      FocusManager.instance.primaryFocus?.unfocus();
      // Without this, typing in the same field again is ignored.
      t.binding.focusedEditable = null;
      await settle();
      // It slides away in real time.
      await t.pump(const Duration(seconds: 1));
      await settle();
    }
  }

  void sees(String text) => expect(
    find.textContaining(text),
    findsWidgets,
    reason: 'expected "$text"',
  );

  /// The file itself is on the page. Its name isn't written on it.
  void seesFile(String name) => expect(
    find.byWidgetPredicate((w) => w is FilePreview && w.ref.endsWith(name)),
    findsWidgets,
    reason: 'expected the file "$name"',
  );

  void misses(String text) => expect(find.text(text), findsNothing);

  Future<void> close() async {
    await t.pumpWidget(const SizedBox());
    await t.pump(Duration(seconds: onDevice ? 1 : 40));
  }
}

void flow(
  String name,
  Role? role,
  String start,
  Future<void> Function(Robot) run,
) => testWidgets(name, (t) async {
  final semantics = t.ensureSemantics();
  final r = Robot(t);
  await r.open(role, start);
  await run(r);
  await r.close();
  semantics.dispose();
});

/// Remembers which files were opened. [shows] false means no app could.
class FixturePreviews implements FilePreviewService {
  FixturePreviews({this.shows = true, this.image});
  final bool shows;
  final Uint8List? image;
  final asked = <String>[], opened = <String>[];

  @override
  Future<Uint8List?> picture(String ref) async {
    asked.add(ref);
    return image;
  }

  @override
  Future<bool> open(String ref) async {
    opened.add(ref);
    return shows;
  }
}

/// Remembers what would have been written instead of opening a system sheet.
class FixtureExports implements ExportService {
  FixtureExports({this.answer = true, this.fails = false});
  final bool answer, fails;
  final saved = <(String name, String type, Uint8List bytes)>[];
  final shared = <(String name, String type, Uint8List bytes)>[];

  @override
  Future<bool> save(String name, String type, Uint8List bytes) async {
    if (fails) throw PlatformException(code: 'export_failed');
    saved.add((name, type, bytes));
    return answer;
  }

  @override
  Future<bool> share(String name, String type, Uint8List bytes) async {
    if (fails) throw PlatformException(code: 'export_failed');
    shared.add((name, type, bytes));
    return answer;
  }
}

/// Isolated selector and persistence boundary for navigation tests.
class FixtureUploads implements UploadService {
  FixtureUploads([List<String>? files]) : files = [...?files];
  final List<String> files;
  final requests = <FileUse>[];

  @override
  Future<PickedUpload?> pick(FileUse use) async {
    requests.add(use);
    final name = files.isEmpty ? 'sample-deliverable.mp4' : files.removeAt(0);
    return PickedUpload(
      name,
      3,
      () => Stream.value(Uint8List.fromList([1, 2, 3])),
    );
  }

  @override
  Future<String> save(
    PickedUpload source,
    UploadControl control,
    UploadProgress progress, {
    int? maxBytes,
  }) async {
    var bytes = 0;
    await for (final chunk in source.stream()) {
      control.check();
      bytes += chunk.length;
      progress(bytes);
    }
    control.beginCommit();
    return Uri.file('/fixture/${source.name}').toString();
  }
}
