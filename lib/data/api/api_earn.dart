import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/earn_repository.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../ui/core/theme/photos.dart';
import '../uploads/upload.dart';
import 'api_creator.dart';
import 'api_json.dart';
import 'api_store.dart';

/// Create and earn for all three sides.
mixin ApiEarn on ApiStore, ApiCreator implements EarnRepository {
  static const krietas = Person(
    id: 'krietas',
    name: 'Krietas',
    handle: '@krietas',
    photo: Photos.krietasMark,
    verified: true,
    isBrand: true,
  );

  Future<String> get _role async => (await whoAmI()).str('role');

  /// Where brands and the Krietas team send the same request.
  Future<String> _base() async =>
      await _role == 'admin' ? '/admin/earn' : '/earn';

  EarnCampaign earnCampaignFrom(Json c) {
    final fit = c.child('fit'), money = c.child('money');
    final by = c.child('brand');
    return EarnCampaign(
      id: c.str('id'),
      title: c.str('title'),
      photo: api.link(c.text('thumbnail_url')),
      brand: c.flag('by_krietas') || by == null ? krietas : brandPerson(by),
      closes: DateTime.tryParse(c.str('closes_on')) ?? DateTime.now(),
      brief: c.str('brief'),
      checklist: c.strings('checklist'),
      views: c.count('views'),
      creators: c.count('creators', 1),
      platforms: c.platforms('platforms'),
      who: switch (c.str('audience')) {
        'everyone' => EarnWho.everyone,
        'not_verified' => EarnWho.notVerified,
        _ => EarnWho.verified,
      },
      minFollowers: c.count('min_followers'),
      categories: c.strings('categories'),
      payAfter: c.count('pay_after_days', 14),
      stage: EarnStage.values.asNameMap()[c.str('stage')] ?? EarnStage.closed,
      joined: c.count('joined'),
      counted: c.count('counted_views'),
      note: c.str('note'),
      held: money?.count('held'),
      perView: c.count('price_per_view', 1),
      fit: fit == null
          ? null
          : (
              verified: fit.flag('verified'),
              followers: fit.flag('followers'),
              category: fit.flag('category'),
            ),
    );
  }

  EarnVideo _video(Json v) {
    final due = v.time('review_due_at');
    final days = v['days'] == null ? null : v.rows('days');
    final average = v.child('average');
    final sent = v.time('sent_at');
    final cover = v.text('thumbnail_url');
    return EarnVideo(
      id: v.str('id'),
      campaignId: v.str('campaign_id'),
      creator: creatorPerson(v.child('creator') ?? Json()),
      platform: platformOf(v.str('platform')) ?? Platform.tiktok,
      views: v.count('views'),
      counting: v['views'] == null,
      likes: v.count('likes'),
      comments: v.count('comments'),
      shares: v.count('shares'),
      status:
          EarnStatus.values.asNameMap()[v.str('status')] ?? EarnStatus.review,
      daysLeft: v.flag('late') || due == null
          ? 0
          : (-daysAgo(due)).clamp(1, Fees.now.reviewDays),
      pays:
          DateTime.tryParse(v.str('pays_on')) ??
          v.time('paid_at') ??
          DateTime.now(),
      when: sent == null ? '' : '${dayTitle(sent)}, ${clock(sent)}',
      link: v.str('link').replaceFirst(RegExp('^https?://(www[.])?'), ''),
      note: v.str('note'),
      topics: v.strings('topics'),
      file: v.text('file_url') == null ? null : api.link(v.text('file_url')),
      photo: cover == null ? null : api.link(cover),
      // The API keeps the total of each day. The chart shows what was new, so
      // the first day is only where counting starts.
      days: [
        for (var i = 1; i < (days?.length ?? 0); i++)
          (
            DateTime.tryParse(days![i].str('day')) ?? DateTime.now(),
            (days[i].count('views') - days[i - 1].count('views')).clamp(
              0,
              1 << 40,
            ),
          ),
      ],
      average: average == null
          ? null
          : (
              reacted: average.decimal('reacted_percent') ?? 0,
              shares: average.count('shares'),
            ),
      audience: false,
      amount: v.count('earned'),
    );
  }

  @override
  Future<List<EarnCampaign>> earnCampaigns() async => [
    for (final c in await api.all(
      switch (await _role) {
        'admin' => '/admin/earn/campaigns',
        'brand' => '/earn/campaigns/mine',
        _ => '/earn/campaigns',
      },
      {'limit': 50},
    ))
      earnCampaignFrom(c),
  ];

  @override
  Future<EarnCampaign?> earnCampaign(String id) async {
    try {
      return earnCampaignFrom(await api.map('/earn/campaigns/$id'));
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 422) return null;
      rethrow;
    }
  }

  @override
  Future<FundingTotal> earnCost(EarnCampaign campaign) async {
    final q = await api.map('${await _base()}/quote', {
      'views': campaign.views,
    });
    return FundingTotal.fixed(
      q.count('budget'),
      fundingFee: q.count('service_fee'),
      checkoutFee: q.count('checkout_fee'),
      rate: q.decimal('service_fee_percent') ?? FundingTotal.percent,
    );
  }

  static final _apiId = RegExp(r'^[0-9a-f]{8}-[0-9a-f-]{27}$');

  /// A page keeps its own name for a campaign until the API has given one.
  final _earnSaved = <String, String>{};

  @override
  Future<void> deleteEarn(String id) => change(
    () async =>
        api.delete('${await _base()}/campaigns/${_earnSaved[id] ?? id}'),
  );

  @override
  Future<String> saveEarn(EarnCampaign campaign) => change(() async {
    final c = campaign;
    final base = await _base();
    var id = _earnSaved[c.id] ?? (_apiId.hasMatch(c.id) ? c.id : null);
    final body = <String, Object?>{
      'title': c.title,
      'brief': c.brief,
      'checklist': c.checklist,
      'platforms': [for (final p in c.platforms) p.name],
      'categories': c.categories,
      'audience': switch (c.who) {
        EarnWho.everyone => 'everyone',
        EarnWho.verified => 'verified',
        EarnWho.notVerified => 'not_verified',
      },
      'min_followers': c.minFollowers,
      'views': c.views,
      'creators': c.creators,
      'pay_after_days': c.payAfter,
      'closes_on': isoDay(c.closes),
      if (isLocalAttachment(c.photo))
        'thumbnail_key': await sendFile(c.photo, 'campaign'),
    };
    if (id == null) {
      final made = await api.post('$base/campaigns', body) as Map;
      id = _earnSaved[c.id] = Json.from(made).str('id');
    } else {
      await api.patch('$base/campaigns/$id', body);
    }
    if (c.stage == EarnStage.review && base == '/earn') {
      final now = await earnCampaign(id);
      if (now?.stage == EarnStage.changes) {
        await api.post('/earn/campaigns/$id/submit');
      }
    }
    return id;
  });

  @override
  Future<int> earnMatches(
    EarnWho who,
    int followers,
    List<String> makes,
  ) async => (await api.map('${await _base()}/matches', {
    'audience': switch (who) {
      EarnWho.everyone => 'everyone',
      EarnWho.verified => 'verified',
      EarnWho.notVerified => 'not_verified',
    },
    'min_followers': followers,
    'categories': makes,
  })).count('creators');

  @override
  Future<void> setEarnStage(String id, EarnStage stage, {String note = ''}) =>
      change(
        () async => switch (stage) {
          EarnStage.closed => api.post('${await _base()}/campaigns/$id/close'),
          EarnStage.open => api.post('/admin/earn/campaigns/$id/approve'),
          EarnStage.changes => api.post('/admin/earn/campaigns/$id/changes', {
            'note': note,
          }),
          _ => api.post('/earn/campaigns/$id/submit'),
        },
      );

  // Videos --------------------------------------------------------------------

  @override
  Future<List<EarnVideo>> earnVideos({String? campaignId}) async {
    final role = await _role;
    if (role == 'admin') {
      final rows = await api.list('/admin/earn/videos', {
        'campaign_id': ?campaignId,
        // Of all campaigns together, only those the team has to review.
        if (campaignId == null) 'waiting': true,
      });
      return rows.map(_video).toList();
    }
    if (role == 'creator') {
      return [
        for (final v in await myEarnVideos())
          if (campaignId == null || v.campaignId == campaignId) v,
      ];
    }
    final ids = campaignId != null
        ? [campaignId]
        : [
            for (final c in await earnCampaigns())
              if (c.joined > 0) c.id,
          ];
    final found = await each(
      ids,
      (id) => api.list('/earn/campaigns/$id/videos'),
    );
    return [for (final x in found) ...x.map(_video)];
  }

  @override
  Future<List<EarnVideo>> myEarnVideos() async =>
      (await api.list('/earn/videos/mine')).map(_video).toList();

  @override
  Future<EarnVideo?> earnVideo(String id) async {
    try {
      return _video(await api.map('/earn/videos/$id'));
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 422) return null;
      rethrow;
    }
  }

  @override
  Future<void> approveVideo(String id) =>
      change(() async => api.post('${await _base()}/videos/$id/approve'));

  Future<void> _answer(
    String id,
    String what,
    String note,
    List<String> topics,
    String? file,
  ) => change(
    () async => api.post('${await _base()}/videos/$id/$what', {
      'note': note,
      'topics': topics,
      if (file != null && isLocalAttachment(file))
        'file_key': await sendFile(file, 'messages'),
    }),
  );

  @override
  Future<void> askVideoFix(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  }) => _answer(id, 'fix', note, topics, file);

  @override
  Future<void> rejectVideo(
    String id,
    String note, {
    List<String> topics = const [],
    String? file,
  }) => _answer(id, 'reject', note, topics, file);

  static String _web(String link) =>
      link.contains('://') ? link : 'https://$link';

  /// Reading a video can take a while on the platform's side.
  static const _slow = Duration(seconds: 90);

  @override
  Future<FoundVideo> findVideo(EarnCampaign campaign, String link) async {
    final f = Json.from(
      await api.post('/earn/campaigns/${campaign.id}/videos/preview', {
        'link': _web(link),
      }, _slow) as Map,
    );
    int? known(String key) => f[key] == null ? null : f.count(key);
    final s = f.count('duration_seconds');
    return FoundVideo(
      views: known('views'),
      likes: known('likes'),
      comments: known('comments'),
      shares: known('shares'),
      length: s == 0 ? '' : '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}',
      author: f.str('author'),
      photo: f.text('thumbnail_url') == null
          ? null
          : api.link(f.text('thumbnail_url')),
    );
  }

  @override
  Future<String> sendVideo(
    EarnCampaign campaign,
    Platform platform,
    String link,
    FoundVideo found,
  ) => change(
    () async => Json.from(
      await api.post('/earn/campaigns/${campaign.id}/videos', {
        'link': _web(link),
      }, _slow) as Map,
    ).str('id'),
  );

  @override
  Future<void> removeVideo(String id) =>
      change(() => api.delete('/earn/videos/$id'));
}
