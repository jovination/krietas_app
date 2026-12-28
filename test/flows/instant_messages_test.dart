import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  setUpAll(loadFonts);
  instantMessageFlows();
}

void instantMessageFlows() {
  for (final (role, home) in [
    (Role.creator, '/c'),
    (Role.brand, '/b'),
    (Role.admin, '/a'),
  ]) {
    testWidgets('${role.name} messages are usable on the first frame', (
      t,
    ) async {
      final r = Robot(t);
      final data = SampleRepositories();
      final c = data.chats(role).first;
      const latest = 'Updated conversation preview';
      await data.send(role, c.id, const ChatMessage(latest));
      await r.open(role, '$home/chats', wait: false, data: data);
      r.sees(latest);
      expect(
        find.byWidgetPredicate((w) => w is Skeleton && w.active),
        findsNothing,
      );

      await r.tap(c.person.name);
      r.sees(c.person.name);
      r.sees(latest);
      await t.enterText(find.byType(EditableText), 'Draft in progress');
      await data.send(role, c.id, const ChatMessage('A new reply'));
      await t.pump();
      await t.pump();
      r.sees('A new reply');
      expect(
        t.widget<EditableText>(find.byType(EditableText)).controller.text,
        'Draft in progress',
      );
      await r.tap('Send');
      expect(data.chat(role, c.id)!.messages.last.text, 'Draft in progress');
      await r.tap('Back');
      r.sees('Draft in progress');
      await r.tap('New message');
      await t.enterText(find.byType(EditableText), c.person.name);
      await t.pump();
      r.sees(c.person.name);
      await r.close();
    });
  }
}
