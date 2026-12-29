import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/app/session.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/domain/repositories/repositories.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

class _Data extends SampleRepositories implements Present {
  _Data() : super(delay: Duration.zero);
  final said = <bool>[];

  @override
  void present(bool here) => said.add(here);
}

int _dots(WidgetTester t) => t
    .widgetList<FacePhoto>(find.byType(FacePhoto))
    .where((f) => f.online)
    .length;

void main() {
  setUpAll(loadFonts);

  testWidgets('creators and brands see who is active in chats', (t) async {
    for (final role in [Role.creator, Role.brand]) {
      final home = role == Role.creator ? '/c' : '/b';
      final data = SampleRepositories(delay: Duration.zero), r = Robot(t);
      final all = data.chats(role);
      final on = all.firstWhere((c) => c.online);
      final off = all.firstWhere((c) => !c.online);
      await r.open(role, '$home/chats', data: data);
      expect(_dots(t), all.where((c) => c.online).length);
      await r.close();

      await r.open(role, '$home/chats/${on.id}', data: data);
      r.sees('Active now');
      expect(_dots(t), 1);
      await r.close();

      await r.open(role, '$home/chats/${off.id}', data: data);
      r.misses('Active now');
      expect(_dots(t), 0);
      await r.close();

      await r.open(role, '$home/new-message', data: data);
      expect(_dots(t), greaterThan(1));
      await r.close();
    }
  });

  testWidgets('someone is active while signed in with the app open', (t) async {
    final data = _Data();
    final session = Session(MemorySettings(null), data);
    expect(data.said, [false]);
    await session.signIn(Role.creator);
    expect(data.said.last, isTrue);
    for (final (state, here) in [
      (AppLifecycleState.inactive, true),
      (AppLifecycleState.hidden, false),
      (AppLifecycleState.paused, false),
      (AppLifecycleState.hidden, false),
      (AppLifecycleState.inactive, false),
      (AppLifecycleState.resumed, true),
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
      expect(data.said.last, here, reason: '$state');
    }
    await session.signOut();
    expect(data.said.last, isFalse);
    session.dispose();
  });
}
