// Every address written in the code must open a real page.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/router.dart';
import 'package:krietas/app/session.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';

import 'flows/helpers.dart';

void main() {
  test('no dead links', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    final data = SampleRepositories(delay: Duration.zero);
    final router = buildRouter(Session(MemorySettings(null), data));
    final dead = <String>{};
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final code = f.readAsStringSync();
      final links = RegExp(
        r"'((?:/|\$home/|\$\{context\.read<Session>\(\)\.home\}/)[a-z][^'\n]*)'",
      ).allMatches(code);
      for (final l in links) {
        // Those of the API are not pages of the app.
        if (f.path.contains('lib/data/api') &&
            (!RegExp('^/[abc]/').hasMatch(l[1]!) ||
                RegExp(r'\$(rest|page)').hasMatch(l[1]!))) {
          continue;
        }
        // Telegram's own address.
        if (l[1] == '/share/url') continue;
        final any = l[1]!.startsWith(r'$');
        String path(String home) => l[1]!
            .replaceAll(
              RegExp(r'\$\{context\.read<Session>\(\)\.home\}|\$home'),
              home,
            )
            .replaceAll(RegExp(r'\$\{[^}]*\}|\$\w+'), 'x')
            .split('?')
            .first;
        bool opens(String home) =>
            !router.configuration.findMatch(Uri.parse(path(home))).isError;
        // A shared page may link to something only one kind of account has.
        if (!(any ? ['/c', '/b', '/a'].any(opens) : opens(''))) {
          dead.add('${l[1]}  (${f.path.split('/').last})');
        }
      }
    }
    expect(dead, isEmpty, reason: dead.join('\n'));
  });
}
