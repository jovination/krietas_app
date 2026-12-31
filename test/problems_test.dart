// What people see when something is in the way.
import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart' hide Platform;
import 'package:krietas/domain/repositories/repositories.dart';

import 'package:krietas/ui/core/kit.dart';

import 'flows/helpers.dart';

class Broken extends SampleRepositories {
  Broken(this.error) : super(delay: Duration.zero);

  Exception? error;

  @override
  Future<Wallet> wallet() async {
    if (error != null) throw error!;
    return super.wallet();
  }
}

/// Pages and the menu that ask for two things at once.
class NoLine extends SampleRepositories {
  NoLine() : super(delay: Duration.zero);

  @override
  Future<List<Person>> people([String name = '']) async =>
      throw const OfflineException();
  @override
  Future<List<Campaign>> open() async => throw const OfflineException();
  @override
  Future<Person> me(Role role) async => throw const OfflineException();
  @override
  Future<Counts> counts(Role role) async => throw const OfflineException();
}

class NotVerified extends SampleRepositories {
  NotVerified() : super(delay: Duration.zero);

  @override
  Future<Account> account() async =>
      (await super.account()).copyWith(kyc: Kyc.none);
}

void main() {
  setUpAll(loadFonts);

  Future<Robot> open(WidgetTester t, SampleRepositories data) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/earnings', data: data);
    return r;
  }

  testWidgets('offline, then back', (t) async {
    final data = Broken(const OfflineException());
    final r = await open(t, data);
    r.sees('You’re offline');
    data.error = null;
    await r.tap('Try again');
    r.sees('427,500');
    await r.close();
  });

  testWidgets('offline is also said when two things load at once', (t) async {
    final r = Robot(t);
    await r.open(Role.creator, '/c/search', data: NoLine());
    r.sees('You’re offline');
    r.misses('That didn’t load');
    await r.close();
  });

  testWidgets('a problem on our side', (t) async {
    final r = await open(t, Broken(Exception('500')));
    r.sees('That didn’t load');
    await r.close();
  });

  testWidgets('verify before the first withdrawal', (t) async {
    final r = await open(t, NotVerified());
    await r.tap('Withdraw');
    r.sees('Verify once to withdraw');
    await r.tap('Verify my identity');
    r.misses('Verify once to withdraw');
    await r.close();
  });

  testWidgets('the first page shows the logo in the middle', (t) async {
    final r = Robot(t);
    await r.open(null, '/', wait: false);
    final logo = t.getCenter(find.byType(Wordmark));
    expect(logo.dx, closeTo(201, 1));
    expect(logo.dy, closeTo(437, 1));
    await r.close();
  });
}
