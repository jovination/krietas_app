import 'dart:io' show Directory, File, Link;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:krietas/data/repositories/sample_repositories.dart';
import 'package:krietas/data/uploads/local_upload_io.dart';
import 'package:krietas/data/uploads/upload.dart';
import 'package:krietas/domain/models/brand.dart';
import 'package:krietas/domain/models/models.dart';

void main() => attachmentRestartChecks();

void attachmentRestartChecks() {
  late Directory root;
  setUp(() {
    root = Directory.systemTemp.createTempSync('krietas-mock-');
  });
  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  SampleRepositories reopen() => SampleRepositories(
    delay: Duration.zero,
    attachmentStore: DeviceAttachmentStore(root),
  );
  Future<String> save(String name) => LocalUploadService(directory: root).save(
    PickedUpload(name, 3, () => Stream.value(Uint8List.fromList([4, 8, 1]))),
    UploadControl(),
    (_) {},
  );

  test('Shared file survives role and container restart until its last owner removes it', () async {
    var data = reopen();
    final file = await save('mock-image.jpg');
    await save('abandoned.pdf');
    await data.editOwner(
      Role.creator,
      (p) => p.edited(
        portfolio: [
          Work(file, '', title: 'Mock portfolio', files: [file]),
        ],
      ),
    );
    final thread = data.chats(Role.admin).first;
    await data.send(
      Role.admin,
      thread.id,
      ChatMessage('mock-image.jpg', file: file, mine: true),
    );
    final moved = await root.rename('${root.path}-relocated');
    root = moved;
    data = reopen();
    final effective = data
        .ownerProfile(Role.creator)
        .portfolio
        .single
        .files
        .single;
    expect(effective, isNot(file));
    expect(File.fromUri(Uri.parse(effective)).readAsBytesSync(), [4, 8, 1]);
    expect(data.chat(Role.admin, thread.id)!.messages.last.file, effective);
    expect(
      data
          .chats(Role.brand)
          .expand((c) => c.messages)
          .any((m) => m.file == effective),
      isFalse,
    );
    expect(
      root
          .listSync(recursive: true)
          .whereType<File>()
          .any((f) => f.uri.pathSegments.last == 'abandoned.pdf'),
      isFalse,
    );
    await data.editOwner(Role.creator, (p) => p.edited(portfolio: []));
    data = reopen();
    expect(File.fromUri(Uri.parse(effective)).existsSync(), isTrue);
    expect(data.ownerProfile(Role.creator).portfolio, isEmpty);
    final chat = data.chat(Role.admin, thread.id)!;
    await data.update(
      Role.admin,
      thread.id,
      chat.messages.where((m) => m.file != effective).toList(),
    );
    data = reopen();
    expect(File.fromUri(Uri.parse(effective)).existsSync(), isFalse);
    expect(
      data
          .chat(Role.admin, thread.id)!
          .messages
          .any((m) => m.file == effective),
      isFalse,
    );
  });

  test('An explicitly saved Brand draft retains its fields without an imported cover', () async {
    final data = reopen();
    final base = (await data.brandCampaign('ramadan'))!;
    await data.saveCampaign(
      BrandCampaign(
        id: 'fixture-draft',
        campaign: base.campaign.copyWith(
          title: 'Mock summer brief',
          min: 125000,
          max: 450000,
        ),
        stage: CampaignStage.draft,
        places: 3,
      ),
    );
    final restored = (await reopen().brandCampaign('fixture-draft'))!;
    expect(restored.stage, CampaignStage.draft);
    expect(restored.campaign.title, 'Mock summer brief');
    expect(restored.places, 3);
    expect(restored.campaign.max, 450000);
  });

  test('Reopening restores job, campaign, revision, verification and selected owner records', () async {
    var data = reopen();
    final file = await save('lime-proof.pdf');
    await data.submit(
      'lime-case',
      [file],
      note: 'Isolated revision',
      postedOn: 'Instagram',
    );
    final owner = data.ownerProfile(Role.brand);
    final campaign = (await data.brandCampaign('ramadan'))!;
    await data.saveCampaign(
      campaign.copyWith(campaign: campaign.campaign.copyWith(photo: file)),
    );
    final delivery = (await data.deliveries()).firstWhere(
      (d) => d.status == JobStatus.review,
    );
    await data.askRevision(
      delivery,
      'Use the reference',
      photo: file,
      topics: ['Lighting'],
    );
    await data.submitVerification(
      (await data.account()).copyWith(
        document: file,
        legalName: 'Sample Creator',
      ),
    );
    await data.saveBusiness(
      (await data.business()).copyWith(tinFile: () => file, kyc: Kyc.review),
    );
    data = reopen();
    final job = (await data.job('lime-case'))!;
    expect(job.files, [file]);
    expect(job.campaign.brand.name, 'Case Bar');
    expect(job.note, 'Isolated revision');
    expect((await data.brandCampaign('ramadan'))!.campaign.photo, file);
    expect((await data.delivery(delivery.id))!.revisionPhoto, file);
    expect((await data.delivery(delivery.id))!.revisionTopics, ['Lighting']);
    expect((await data.account()).document, file);
    expect((await data.business()).tinFile, file);
    expect(
      data.verificationFor(owner.id)!.files.any((d) => d.$2 == file),
      isTrue,
    );
    expect(
      data.verificationFor(data.ownerProfile(Role.creator).id)!.files.single.$2,
      file,
    );
  });

  test('Cleanup preserves legacy and external bytes and fails closed on an unreadable index', () async {
    final legacy = Directory('${root.path}/attachment-legacy')..createSync();
    final outside = Directory.systemTemp.createTempSync('krietas-unmanaged-');
    addTearDown(() => outside.deleteSync(recursive: true));
    final other = File('${outside.path}/kept.txt')
      ..writeAsStringSync('fixture');
    Link('${root.path}/attachment-v2-link').createSync(outside.path);
    reopen();
    expect(legacy.existsSync(), isTrue);
    expect(other.existsSync(), isTrue);
    final file = await save('pending.pdf');
    File('${root.path}/owners-v1.json').writeAsStringSync('{broken');
    expect(reopen, throwsFormatException);
    expect(File.fromUri(Uri.parse(file)).existsSync(), isTrue);
  });
}
