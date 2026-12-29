import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/domain/models/models.dart';
import 'package:krietas/ui/core/kit.dart';

import 'helpers.dart';

void main() {
  test('a file in the inbox reads as what it is', () {
    const words = {
      'Attachment: PXL_20261228_0934093043 (1).jpg': 'Photo',
      'Attachment: clip.MP4': 'Video',
      'Attachment: brief.pdf': 'File',
      '3 attachments': '3 files',
      'See you at 9': 'See you at 9',
    };
    words.forEach((from, to) => expect(fileWords(from), to));
  });

  for (final (role, home) in [
    (Role.creator, 'c'),
    (Role.brand, 'b'),
    (Role.admin, 'a'),
  ]) {
    testWidgets('${role.name} can take a file back before sending', (t) async {
      final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
      final id = data.chats(role).first.id;
      final before = data.chat(role, id)!.messages.length;
      await r.open(
        role,
        '/$home/chats/$id',
        data: data,
        uploads: FixtureUploads(['brief.pdf', 'brief.pdf']),
      );
      await r.tap('Add to message');
      await r.tap('File');
      await r.tap('Remove');
      expect(data.chat(role, id)!.messages, hasLength(before));
      await r.tap('Add to message');
      await r.tap('File');
      await r.tap('Send');
      expect(data.chat(role, id)!.messages, hasLength(before + 1));
      expect(data.chat(role, id)!.last, 'File');
      r.sees('brief.pdf');
      await r.close();
    });

    testWidgets('${role.name} opens photos that were sent and received', (
      t,
    ) async {
      final r = Robot(t), data = SampleRepositories(delay: Duration.zero);
      final id = data.chats(role).first.id;
      await data.update(role, id, const [
        ChatMessage('', photo: 'https://files.example.test/1'),
        ChatMessage('', photo: 'https://files.example.test/2', mine: true),
        ChatMessage('Brief.pdf', file: 'https://files.example.test/b.pdf'),
      ]);
      await r.open(role, '/$home/chats/$id', data: data);
      final photos = find.bySemanticsLabel('Open photo');
      expect(photos, findsNWidgets(2));
      expect(t.getSize(photos.first), t.getSize(photos.last));
      r.sees('Brief.pdf');
      for (final one in [photos.first, photos.last]) {
        await t.tap(one);
        await r.settle();
        expect(find.byType(PhotoPreview), findsOneWidget);
        await r.tap('Close');
      }
      await r.close();
    });
  }
}
