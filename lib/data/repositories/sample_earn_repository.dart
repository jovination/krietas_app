import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/earn_repository.dart';
import '../../domain/use_cases/fees.dart';
import '../services/sample_data.dart';
import '../services/sample_earn.dart';
import 'attachment_records.dart';
import 'sample_store.dart';

/// One store for all three sides, so what a brand decides is what the creator
/// and the Krietas team see.
mixin SampleEarnRepository on SampleStore implements EarnRepository {
  List<EarnCampaign> _earn = SampleEarn.campaigns;
  List<EarnVideo> _videos = SampleEarn.videos;

  @override
  RecordMap attachmentRecords() => {
    ...super.attachmentRecords(),
    'earn': [
      for (final c in _earn)
        if (keepOwner(
          'earn',
          c.id,
          c.stage == EarnStage.draft || containsDeviceFile(c.photo),
        ))
          encodeEarn(c),
    ],
  };

  @override
  void restoreAttachments(RecordMap state) {
    super.restoreAttachments(state);
    final saved = records(state, 'earn').map(decodeEarn).toList();
    _earn = [...saved, ..._earn.where((c) => !saved.any((s) => s.id == c.id))];
  }

  List<NextStep> earnNext(String brandId) => [
    for (final c in _earn)
      if (c.brand.id == brandId && c.stage == EarnStage.open)
        if (_waiting(c.id) case final n when n > 0)
          NextStep(
            n == 1 ? 'Review 1 video' : 'Review $n videos',
            c.title,
            '/b/earn/${c.id}?tab=1',
            photo: c.photo,
            icon: NextIcon.eye,
          ),
  ];

  int _waiting(String id) => _videos
      .where(
        (v) => v.campaignId == id && v.status == EarnStatus.review && !v.late,
      )
      .length;

  List<EarnCampaign> get earnAll => _earn;

  /// Videos the Krietas team has to review.
  int get earnForKrietas => _videos
      .where(
        (v) =>
            v.status == EarnStatus.review &&
            (v.late || (earnNow(v.campaignId)?.byKrietas ?? false)),
      )
      .length;

  EarnCampaign? earnNow(String id) =>
      _earn.where((c) => c.id == id).firstOrNull;

  @override
  Future<List<EarnCampaign>> earnCampaigns() => after(() => _earn);

  @override
  Future<EarnCampaign?> earnCampaign(String id) => after(() => earnNow(id));

  void putEarn(EarnCampaign campaign) => _earn = earnNow(campaign.id) == null
      ? [campaign, ..._earn]
      : [for (final c in _earn) c.id == campaign.id ? campaign : c];

  @override
  Future<String> saveEarn(EarnCampaign campaign) => change(() {
    putEarn(campaign);
    return campaign.id;
  });

  @override
  Future<void> deleteEarn(String id) =>
      change(() => _earn = _earn.where((c) => c.id != id).toList());

  @override
  Future<FundingTotal> earnCost(EarnCampaign campaign) =>
      after(() => FundingTotal(campaign.budget));

  @override
  Future<int> earnMatches(EarnWho who, int followers, List<String> makes) =>
      after(
        () =>
            (const {
                  1000: 4800,
                  10000: 1240,
                  50000: 310,
                  100000: 90,
                }[followers] ??
                1240) *
            (who == EarnWho.everyone ? 3 : 2) ~/
            2 *
            (makes.isEmpty ? 3 : makes.length + 1) ~/
            3,
      );

  @override
  Future<void> setEarnStage(String id, EarnStage stage, {String note = ''}) =>
      change(() {
        final c = earnNow(id);
        if (c != null) putEarn(c.copyWith(stage: stage, note: note));
      });

  @override
  Future<List<EarnVideo>> earnVideos({String? campaignId}) => after(
    () => _videos
        .where((v) => campaignId == null || v.campaignId == campaignId)
        .toList(),
  );

  @override
  Future<EarnVideo?> earnVideo(String id) =>
      after(() => _videos.where((v) => v.id == id).firstOrNull);

  @override
  Future<List<EarnVideo>> myEarnVideos() => after(
    () => _videos.where((v) => v.creator.id == Sample.jovination.id).toList(),
  );

  /// A video is decided once. A second tap changes nothing.
  Future<void> _decide(String id, EarnVideo Function(EarnVideo) to) => change(
    () => _videos = [
      for (final v in _videos)
        v.id == id && v.status == EarnStatus.review ? to(v) : v,
    ],
  );

  @override
  Future<void> approveVideo(String id) => _decide(
    id,
    (v) => v.decided(
      EarnStatus.approved,
      pays: payDay(earnNow(v.campaignId)?.payAfter ?? 14),
    ),
  );

  static DateTime payDay(int after) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + after);
  }

  @override
  Future<void> askVideoFix(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  }) => _decide(
    id,
    (v) => v.decided(EarnStatus.fix, note: note, topics: topics, file: file),
  );

  @override
  Future<void> rejectVideo(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  }) => _decide(
    id,
    (v) =>
        v.decided(EarnStatus.rejected, note: note, topics: topics, file: file),
  );

  @override
  Future<FoundVideo> findVideo(EarnCampaign campaign, String link) => after(
    () => const FoundVideo(
      views: 620,
      likes: 45,
      comments: 6,
      shares: 9,
      length: '0:34',
    ),
  );

  @override
  Future<String> sendVideo(
    EarnCampaign campaign,
    Platform platform,
    String link,
    FoundVideo found,
  ) => change(() {
    const me = Sample.jovination;
    final id = '${campaign.id}-${me.id}';
    final before = _videos.where((v) => v.id == id).firstOrNull;
    // A video that is being reviewed or was approved stays as it is.
    if (before != null &&
        before.status != EarnStatus.fix &&
        before.status != EarnStatus.rejected) {
      return id;
    }
    _videos = [
      EarnVideo(
        id: id,
        campaignId: campaign.id,
        creator: me,
        platform: platform,
        views: found.views ?? 0,
        likes: found.likes ?? 0,
        comments: found.comments ?? 0,
        shares: found.shares ?? 0,
        when: 'Just now',
        link: link,
      ),
      for (final v in _videos)
        if (v.id != id) v,
    ];
    final now = earnNow(campaign.id);
    if (before == null && now != null) {
      putEarn(
        now.copyWith(
          joined: now.joined + 1,
          counted: now.counted + (found.views ?? 0),
        ),
      );
    }
    return id;
  });

  @override
  Future<void> removeVideo(String id) => change(() {
    final gone = _videos.where((v) => v.id == id).firstOrNull;
    if (gone == null) return;
    _videos = _videos.where((v) => v.id != id).toList();
    if (earnNow(gone.campaignId) case final now?) {
      putEarn(
        now.copyWith(
          joined: (now.joined - 1).clamp(0, now.creators),
          counted: (now.counted - gone.views).clamp(0, now.views),
        ),
      );
    }
  });
}
