import 'dart:async';

import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/both.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/post_link.dart';
import '../../ui/core/theme/photos.dart';
import '../uploads/upload.dart';
import 'api_json.dart';
import 'api_store.dart';

/// Profiles, home, campaigns, work and money of a creator.
mixin ApiCreator on ApiStore
    implements
        ProfileRepository,
        FeedRepository,
        CampaignRepository,
        WorkRepository,
        MoneyRepository {
  // Profiles ------------------------------------------------------------------

  static const _nobody = Person(id: '', name: '', handle: '', photo: '');
  final _owners = <Role, Person>{};

  /// The API's own name for each piece of work.
  final _workIds = Expando<String>();

  @override
  void forgetPerson() {
    super.forgetPerson();
    _owners.clear();
    _accountIds.clear();
  }

  @override
  Person ownerProfile(Role role) => _owners[role] ?? _nobody;

  @override
  Future<Person> me(Role role) async {
    if (role == Role.admin) {
      final me = await whoAmI();
      return _owners[role] = Person(
        id: me.str('id'),
        name: me.str('name', 'Krietas team'),
        handle: '',
        photo: Photos.krietasMark,
      );
    }
    if (role == Role.brand) {
      final b = await api.map('/brands/me');
      return _owners[role] = brandPerson(b);
    }
    final own = api.map('/creators/me');
    final numbers = api.map('/creators/me/insights');
    final work = own.then(
      (c) => api.list('/creators/${c.str('user_id')}/portfolio'),
    );
    await Future.wait([own, numbers, work]);
    final c = await own, content = await numbers, items = await work;
    return _owners[role] = creatorPerson(
      c,
      er: _engagement(content.rows('accounts')),
      portfolio: _portfolio(items),
    ).edited(makes: c.strings('categories'));
  }

  double? _engagement(List<Json> accounts) {
    final all = [for (final a in accounts) ?a.decimal('engagement_rate')];
    return all.isEmpty ? null : all.reduce((a, b) => a + b) / all.length;
  }

  static final _file = RegExp(
    r'\.(jpe?g|png|webp|gif|heic|mp4|mov|m4v|webm)$',
    caseSensitive: false,
  );

  static bool _isFile(String? address) =>
      address != null && _file.hasMatch(Uri.tryParse(address)?.path ?? '');

  /// Work can be a picture, or only a link to a post. A link has the picture
  /// of the post when that post is known.
  List<Work> _portfolio(List<Json> items, [List<Json> posts = const []]) => [
    for (final x in items)
      if ((x.text('image_url'), x.text('url')) case (final image, final url)
          when image != null || url != null)
        _named(
          Work(
            image != null && (image != url || _isFile(image))
                ? api.link(image, post: url)
                : _isFile(url)
                ? api.link(url)
                : _known(posts, url)?.text('thumbnail_url') != null
                ? api.link(_known(posts, url)!.text('thumbnail_url'), post: url)
                : PostLink.of(url!)?.cover ?? '',
            switch (_known(posts, url)) {
              final p? => shortCount(p.count('likes')),
              null => '',
            },
            title: withoutHashtags(x.str('description')),
            link: _isFile(url) ? '' : url ?? '',
          ),
          x.str('id'),
        ),
  ];

  static Json? _known(List<Json> posts, String? url) => url == null
      ? null
      : posts.where((p) => PostLink.same(p.str('url'), url)).firstOrNull;

  Work _named(Work w, String id) {
    _workIds[w] = id;
    return w;
  }

  @override
  Future<void> editOwner(
    Role role,
    Person Function(Person) update,
  ) => change(() async {
    final now = await me(role);
    final next = update(now);
    final photo = next.photo == now.photo
        ? null
        : await sendPicture(next.photo, 'avatar');
    String? changedTo(String a, String b) => a == b ? null : b.trim();
    final body = <String, Object?>{
      'name': ?changedTo(now.name, next.name),
      'location': ?changedTo(now.city, next.city),
      if (role == Role.brand) ...{
        'logo_url': ?photo,
        'description': ?changedTo(now.bio, next.bio),
        'industry': ?changedTo(now.handle, next.handle),
        'website': ?changedTo(now.website ?? '', next.website ?? ''),
      } else ...{
        'avatar_url': ?photo,
        'bio': ?changedTo(now.bio, next.bio),
        if (!identical(next.makes, now.makes)) 'categories': next.makes,
        'username': ?changedTo(now.handle, next.handle)?.replaceFirst('@', ''),
        if (next.priceRange != now.priceRange) ...{
          'price_min': next.priceRange?.$1,
          'price_max': next.priceRange?.$2,
        },
      },
    };
    if (body.isNotEmpty) {
      await api.patch(role == Role.brand ? '/brands/me' : '/creators/me', body);
    }
    if (role == Role.creator) {
      await _savePortfolio(now.portfolio, next.portfolio);
    }
    forgetPeople();
    await me(role);
  });

  Future<void> _savePortfolio(List<Work> before, List<Work> after) async {
    final kept = {for (final w in after) ?_workIds[w]};
    for (final w in before) {
      if (_workIds[w] case final id? when !kept.contains(id)) {
        await api.delete('/creators/me/portfolio/$id');
      }
    }
    // New work goes first on the profile, as it does in the app.
    for (final (i, w) in after.indexed) {
      if (_workIds[w] != null) continue;
      final files = w.files.isEmpty ? [w.photo] : w.files;
      for (final f in files) {
        final image = f.isEmpty ? '' : await sendPicture(f, 'portfolio');
        // Saved by an earlier try that stopped halfway.
        if (image.isNotEmpty && before.any((b) => b.photo == image)) {
          continue;
        }
        await api.post('/creators/me/portfolio', {
          if (image.isNotEmpty) 'image_url': image,
          if (w.link.isNotEmpty) 'url': w.link,
          if (w.title.isNotEmpty) 'description': w.title,
          'sort_order': i,
        });
      }
    }
  }

  @override
  Future<Person> person(String id) async => (await publicProfile(id)).person;

  @override
  Future<PublicProfile> publicProfile(String id) async {
    // All at once, so the page waits for the slowest and not for the sum.
    final work = api.list('/creators/$id/portfolio');
    final numbers = _numbers(id);
    final written = api
        .list('/creators/$id/reviews')
        .then(
          (all) => Future.wait([
            for (final r in all)
              brand(r.str('reviewer_id'))
                  .then((b) => _review(r, b.name, '', b.photo)),
          ]),
        );
    for (final part in [work, numbers, written]) {
      part.ignore();
    }
    final Json c;
    try {
      c = await api.map('/creators/$id');
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
      return _publicBrand(id);
    }
    await Future.wait([work, numbers, written]);
    final content = await numbers;
    final accounts = [
      for (final a in content.rows('accounts'))
        if (a.str('status') == 'connected') a,
    ];
    final posts = content.rows('top_content');
    final best = [...posts]
      ..sort((a, z) => z.count('likes').compareTo(a.count('likes')));
    final views = [
      for (final a in accounts)
        if (a.decimal('avg_views') case final v? when v > 0) v,
    ];
    final person = creatorPerson(
      c,
      er: _engagement(accounts),
      portfolio: _portfolio(await work, posts),
    ).edited(makes: c.strings('categories'));
    return PublicProfile(
      person,
      rating: c.decimal('rating_avg'),
      completedGigs: '${c.count('completed_gigs')}',
      reviews: await written,
      accounts: [
        for (final p in Platform.values)
          for (final a in accounts)
            if (a.str('platform') == p.name) _shown(p, a),
      ],
      posts: [
        for (final p in Platform.values)
          if (posts.where((x) => x.str('platform') == p.name) case final own
              when own.isNotEmpty)
            (platform: p, posts: own.take(4).map(_post).toList()),
      ],
      top: best.take(2).map(_post).toList(),
      averageViews: views.isEmpty
          ? null
          : shortCount((views.reduce((a, b) => a + b) / views.length).round()),
      history: _history(content),
    );
  }

  /// Followers over time are only for brands and admins. Others get the
  /// accounts and posts, and without those the profile still opens.
  Future<Json> _numbers(String id) async {
    for (final part in const ['insights', 'content']) {
      try {
        return await api.map('/creators/$id/$part');
      } on ApiException {
        continue;
      }
    }
    return Json();
  }

  List<(DateTime, int)> _history(Json i) => [
    for (final d in i.rows('daily_analytics'))
      (DateTime.parse(d.str('date')), d.count('followers')),
  ];

  SocialAccount _shown(Platform p, Json a) {
    final er = a.decimal('engagement_rate');
    return SocialAccount(
      p,
      handle: '@${a.str('username')}',
      followers: shortCount(a.count('followers')),
      er: er == null ? '–' : percent(er),
      link: a.text('profile_url'),
    );
  }

  Future<PublicProfile> _publicBrand(String id) async {
    final b = await api.map('/brands/$id');
    final open = [
      for (final c in await _public())
        if (c.brand.id == id) c,
    ];
    final person = brandPerson(b, campaigns: open.length);
    return PublicProfile(
      person,
      openCampaigns: [for (final c in open) Campaign.by(person, c)],
    );
  }

  Review _review(Json r, String title, String person, String photo) => Review(
    title,
    person,
    photo,
    r.count('rating').toDouble(),
    r.str('feedback'),
  );

  @override
  Future<Counts> counts(Role role) async {
    final c = await api.map('/me/counts');
    return Counts(
      chats: c.count('chats'),
      notices: c.count('notices'),
      work: c.count('work'),
      toFix: c.count('to_fix'),
      payouts: c.count('payouts'),
      reports: c.count('reports'),
    );
  }

  // Social accounts -----------------------------------------------------------

  final _accountIds = <Platform, String>{};
  final _followers = <Platform, int>{};

  @override
  Future<List<SocialAccount>> accounts() async {
    final all = (await api.map('/creators/me/social/accounts'))
        .rows('accounts');
    _accountIds.clear();
    _followers.clear();
    return [
      for (final p in Platform.values)
        _account(
          p,
          all
              .where(
                (a) => a.str('platform') == p.name && a.str('status') != 'none',
              )
              .firstOrNull,
        ),
    ];
  }

  SocialAccount _account(Platform p, Json? a) {
    if (a == null) return SocialAccount(p);
    _accountIds[p] = a.str('id');
    _followers[p] = a.count('followers');
    return _shown(p, a);
  }

  @override
  Future<CreatorInsights> insights() async {
    final i = await api.map('/creators/me/insights');
    final list = await accounts();
    final total = list.fold(0, (a, x) => a + (_followers[x.platform] ?? 0));
    final er = _engagement(i.rows('accounts'));
    return CreatorInsights(
      accounts: list,
      followers: shortCount(total),
      er: er == null ? '–' : percent(er),
      history: _history(i),
      top: [for (final c in i.rows('top_content').take(4)) _post(c)],
    );
  }

  Work _post(Json c) => Work(
    api.link(c.text('thumbnail_url'), post: c.text('url')),
    shortCount(c.count('likes')),
    title: switch (withoutHashtags(c.str('caption'))) {
      '' =>
        '${Platform.values.where((p) => p.name == c.str('platform')).firstOrNull?.label ?? 'Social'} post',
      final words => words,
    },
    comments: shortCount(c.count('comments')),
    link: c.str('url'),
  );

  @override
  Future<List<AccountPosts>> topPosts() async {
    final parts = (accounts(), api.map('/creators/me/insights'));
    final (list, i) = await parts.wait;
    return [
      for (final a in list)
        if (a.connected)
          (
            platform: a.platform,
            posts: [
              for (final c in i.rows('top_content'))
                if (c.str('platform') == a.platform.name) _post(c),
            ].take(4).toList(),
          ),
    ];
  }

  /// Looking up an account can take a while on the platform's side.
  static const _slow = Duration(seconds: 90);

  Future<SocialAccount> _lookUp(Platform p) async =>
      (await accounts()).firstWhere((a) => a.platform == p);

  @override
  Future<SocialAccount> connect(
    Platform platform,
    String handle,
  ) => change(() async {
    await api.write(
      'POST',
      '/creators/me/social/connect',
      query: {
        'platform': platform.name,
        'username': handle.replaceFirst('@', ''),
        'wait': true,
      },
      wait: _slow,
    );
    final a = await _lookUp(platform);
    if (!a.connected) {
      throw const ApiException(
        'We couldn’t find that account. Check the name and that it is public.',
      );
    }
    return a;
  });

  @override
  Future<SocialAccount> refresh(Platform platform) => change(() async {
    await api.write(
      'POST',
      '/creators/me/social/refresh',
      query: {'platform': platform.name, 'wait': true},
      wait: _slow,
    );
    return _lookUp(platform);
  });

  @override
  Future<void> remove(Platform platform) => change(() async {
    if (_accountIds[platform] == null) await accounts();
    final id = _accountIds[platform];
    if (id != null) await api.delete('/creators/me/social/accounts/$id');
  });

  // Home ----------------------------------------------------------------------

  /// Videos sent to Create and earn, from the earn part.
  Future<List<EarnVideo>> myEarnVideos();

  @override
  Future<CreatorHomeData> creatorHome() async {
    if (api.tokens.tokens == null) {
      // A guest sees what is open to everyone.
      final open = await _public();
      final brands = {for (final c in open.reversed) c.brand.id: c};
      return CreatorHomeData(
        stories: [
          for (final c in brands.values.toList().reversed)
            Story(c.brand, campaignId: c.id),
        ],
        next: const [],
        feed: [for (final c in open) CampaignItem(c)],
      );
    }
    final home = await api.map('/creators/me/home');
    final campaigns = [for (final c in home.rows('campaigns')) campaignFrom(c)];
    final brands = [for (final b in home.rows('new_brands')) brandPerson(b)];
    // A campaign always comes first, then something else, so the page never
    // feels like a list.
    final sections = [
      if (home.rows('earn').isNotEmpty) HomeSection.earn,
      HomeSection.tips,
      if (brands.isNotEmpty) HomeSection.newBrands,
      HomeSection.share,
    ];
    final feed = <FeedItem>[];
    for (var i = 0; i < campaigns.length || i < sections.length; i++) {
      if (i < campaigns.length) feed.add(CampaignItem(campaigns[i]));
      if (i < sections.length) feed.add(SectionItem(sections[i]));
    }
    return CreatorHomeData(
      stories: [
        for (final s in home.rows('stories'))
          if (s.rows('campaigns').firstOrNull case final first?)
            Story(
              brandPerson(s.child('brand') ?? Json()),
              campaignId: first.str('id'),
              fresh: s.flag('fresh'),
            ),
      ],
      next: [for (final n in home.rows('next')) _step(n)],
      newBrands: brands,
      feed: feed,
    );
  }

  NextStep _step(Json n) {
    final photo = api.link(n.text('thumbnail_url'));
    final title = n.str('title');
    return switch (n.str('kind')) {
      'withdraw' => NextStep(
        'Withdraw your money',
        '${tsh(n.count('amount'))} is ready',
        '/c/withdraw',
      ),
      'fix_video' => NextStep(
        'Fix your video',
        title,
        '/c/earn/${n.str('earn_campaign_id')}/video',
        photo: photo,
        icon: NextIcon.edit,
      ),
      'send_work' => NextStep(
        'Send your work',
        title,
        '/c/work/${n.str('campaign_id')}',
        photo: photo,
        icon: NextIcon.plus,
      ),
      _ => NextStep(
        'Fix your work',
        title,
        '/c/work/${n.str('campaign_id')}',
        photo: photo,
        icon: NextIcon.edit,
      ),
    };
  }

  @override
  Future<void> seeStories(String brandId) =>
      change(() => api.post('/creators/me/stories/$brandId/seen'));

  @override
  Future<List<GrowthTip>> tips() async {
    const covers = {
      'proposal': Photos.joel,
      'portfolio': Photos.limeCase,
      'price': Photos.joJackson,
      'filming': Photos.reach,
      'profile': Photos.joyce,
      'delivery': Photos.laptop,
      'earn': Photos.goldenHour,
      'growth': Photos.friends,
    };
    return [
      for (final t in await api.list('/growth-tips'))
        GrowthTip(
          covers[t.str('topic')] ?? Photos.coffee,
          t.str('title'),
          t.strings('steps'),
          t.str('action'),
          switch (t.str('opens')) {
            'campaigns' => '/c/campaigns',
            'portfolio' => '/c/portfolio/add',
            'price' => '/c/price',
            'profile' => '/c/profile/edit',
            'socials' => '/c/socials',
            'earn' => '/c/earn',
            'work' => '/c/work',
            _ => '/c',
          },
        ),
    ];
  }

  @override
  Future<List<Notice>> notices(Role role) async => [
    for (final n in await api.list('/notifications', {'limit': 100}))
      _notice(role, n),
  ];

  Notice _notice(Role role, Json n) {
    final type = n.str('type');
    final kind = switch (type) {
      'accepted' || 'approved' => NoticeKind.accepted,
      'escrow' => NoticeKind.secured,
      'message' => NoticeKind.message,
      'payment' => NoticeKind.money,
      'revision' => NoticeKind.revision,
      'deliverable' => NoticeKind.revision,
      'review' => NoticeKind.review,
      _ => NoticeKind.alert,
    };
    final at = n.time('created_at');
    final when = ago(at), text = fileWords(n.str('description'));
    final whose = n.str('image_kind', 'krietas');
    final square = whose == 'krietas' || whose == 'campaign';
    final own = api.link(n.text('image_url'));
    final picture = own.isEmpty && square ? Photos.krietasMark : own;
    return Notice(
      kind,
      n.str('title'),
      text.isEmpty ? when : '$text · $when',
      picture,
      appRoute(role, n.str('href')),
      unread: !n.flag('read'),
      needsAction: !n.flag('read') && n.str('priority') == 'attention',
      today: at != null && daysAgo(at) == 0,
      id: n.str('id'),
      face: square ? NoticeFace.square : NoticeFace.round,
    );
  }

  @override
  Future<void> readNotice(Role role, Notice notice) async {
    if (notice.id.isEmpty || !notice.unread) return;
    await change(() => api.patch('/notifications/${notice.id}/read'));
  }

  @override
  Future<void> readNotices(Role role) =>
      change(() => api.post('/notifications/read-all'));

  @override
  Future<void> clearNotice(Role role, Notice notice) async {
    if (notice.id.isEmpty) return;
    await change(() => api.delete('/notifications/${notice.id}'));
  }

  @override
  Future<void> clearNotices(Role role) =>
      change(() => api.delete('/notifications'));

  /// Creators meet brands and nobody else. Brands and admins also see creators.
  /// The first ones only: there are too many people to have on a phone, so a
  /// name is looked up by the API.
  @override
  Future<List<Person>> people([String name = '']) async {
    final me = await whoAmI();
    final search = {'limit': 50, if (name.isNotEmpty) 'search': name};
    Future<List<Person>> ask(
      String path,
      Person Function(Json) read, [
      Map<String, Object?> more = const {},
    ]) async => [
      for (final x in (await api.map(path, {...search, ...more})).rows('items'))
        read(x),
    ];
    final parts = switch (me.str('role')) {
      'creator' => [
        await ask('/brands', brandPerson, {'limit': 100}),
      ],
      final role => await both(
        ask('/brands', brandPerson),
        role == 'admin'
            ? ask('/creators/admin/list', creatorPerson)
            : ask('/creators', creatorPerson, {'trusted_first': true}),
      ).then((x) => [x.$1, x.$2]),
    };
    return {for (final p in parts.expand((x) => x)) p.id: p}.values.toList();
  }

  @override
  Future<List<Review>> reviews() async {
    final mine = await api.list('/reviews/me');
    final jobs = {
      for (final a in await api.list('/applications/mine'))
        a.str('campaign_id'): a.str('campaign_title'),
    };
    return each(mine, (r) async {
      final who = await brand(r.str('reviewer_id'));
      return _review(
        r,
        jobs[r.str('campaign_id')] ?? 'Campaign',
        who.name,
        who.photo,
      );
    });
  }

  // Campaigns -----------------------------------------------------------------

  Future<List<Campaign>> _public() async => [
    for (final c in await pages('/campaigns/public'))
      if (c.str('status') == 'OPEN') campaignFrom(c),
  ];

  @override
  Future<List<Campaign>> open() => _public();

  @override
  Future<Campaign> byId(String id) async {
    if (api.tokens.tokens != null) return campaign(id);
    // Without an account only the open campaigns can be read.
    final open = (await _public()).where((c) => c.id == id).firstOrNull;
    return open ??
        (throw const ApiException('This campaign is not open any more.'));
  }

  // Work ----------------------------------------------------------------------

  /// What was sent for each campaign, to change it later.
  final _deliveries = <String, String>{};

  @override
  Future<List<Job>> jobs() async {
    final parts = [
      api.list('/applications/mine', {'limit': 100}),
      api.list('/deliverables/mine'),
      api.list('/escrow/mine'),
    ];
    final fees = rates();
    await Future.wait([...parts, fees]);
    final [applied, sent, funds] = await Future.wait(parts);
    final work = {for (final d in sent) d.str('campaign_id'): d};
    final paid = {for (final e in funds) e.str('campaign_id'): e};
    _deliveries
      ..clear()
      ..addAll({for (final d in sent) d.str('campaign_id'): d.str('id')});
    return each(applied, (a) async {
      final id = a.str('campaign_id');
      Campaign c;
      try {
        c = await campaign(id);
      } on ApiException {
        // A campaign that was taken down still belongs to the job.
        c = campaignFrom({
          'id': id,
          'title': a['campaign_title'],
          'brand_id': a['brand_id'],
          'brand_name': a['brand_name'],
        });
      }
      return _job(a, c, work[id], paid[id]);
    });
  }

  Job _job(Json a, Campaign c, Json? d, Json? fund) {
    final money = fund?.str('status') ?? '';
    final status = switch ((a.str('status'), d?.str('status'))) {
      ('REJECTED', _) => JobStatus.notChosen,
      ('PENDING', _) => JobStatus.pending,
      (_, 'SUBMITTED') => JobStatus.review,
      (_, 'REVISION_REQUESTED') => JobStatus.revision,
      (_, 'APPROVED') => JobStatus.approved,
      _ => JobStatus.accepted,
    };
    // Work starts once the brand's money is held.
    final funded = !const {'', 'initiated', 'cancelled'}.contains(money);
    return Job(
      id: a.str('id'),
      campaign: c,
      price: fund?.count('amount_total') ?? a.count('price_bid'),
      status: status,
      funded: funded,
      idea: a.str('proposal'),
      pastWork: [
        for (final w in a.rows('past_work'))
          api.link(w.text('image_url') ?? w.text('url')),
      ],
      when: switch (status) {
        JobStatus.pending ||
        JobStatus.notChosen => 'sent ${daysAgoText(a.time('applied_at'))}',
        JobStatus.accepted when !funded => 'waiting for the brand’s payment',
        JobStatus.accepted =>
          c.deadline.isEmpty ? 'ready to start' : 'due ${c.closes}',
        JobStatus.approved =>
          'approved ${daysAgoText(fund?.time('released_at') ?? d?.time('updated_at'))}',
        JobStatus.revision => 'asked ${daysAgoText(d?.time('updated_at'))}',
        JobStatus.review =>
          (d?.count('version', 1) ?? 1) > 1
              ? 'version ${d!.count('version')} sent ${daysAgoText(d.time('submitted_at'))}'
              : 'sent ${daysAgoText(d?.time('submitted_at'))}',
      },
      change: status == JobStatus.revision ? d?.text('revision_notes') : null,
      changeTopics: d?.strings('revision_topics') ?? const [],
      changeFile: d?.text('revision_file_url') == null
          ? null
          : api.link(d!.text('revision_file_url')),
      note: d?.str('description') ?? '',
      postedOn: d?.str('posted_on') ?? '',
      link: d?.str('content_link') ?? '',
      files: d == null ? const [] : _files(d),
      version: d?.count('version', 1) ?? 1,
      earlier: [
        for (final e in d?.rows('earlier') ?? const <Json>[]) _files(e),
      ],
    );
  }

  final _fileKeys = <String, String>{};

  List<String> _files(Json d) => [
    for (final f in d.rows('files'))
      _remember(api.link(f.text('url')), f.str('key')),
    if (d.rows('files').isEmpty) ?d.text('url'),
  ];

  /// Links to private files change each time, so the last key behind one is
  /// kept to send the same file again.
  String _remember(String url, String key) {
    if (key.isNotEmpty) _fileKeys[url] = key;
    return url;
  }

  @override
  Future<Job?> job(String campaignId) async =>
      (await jobs()).where((j) => j.campaign.id == campaignId).firstOrNull;

  @override
  Future<void> apply(
    Campaign campaign,
    int price,
    String idea, {
    List<String> pastWork = const [],
  }) => change(() async {
    if (_owners[Role.creator] == null) await me(Role.creator);
    await api.post('/campaigns/${campaign.id}/applications', {
      'proposal': idea,
      'price_bid': price,
      'past_work_ids': [
        for (final w in ownerProfile(Role.creator).portfolio)
          if (pastWork.contains(w.photo)) ?_workIds[w],
      ],
    });
  });

  @override
  Future<void> submit(
    String campaignId,
    List<String> files, {
    String note = '',
    String postedOn = '',
    String link = '',
  }) => change(() async {
    final body = {
      'file_keys': [
        for (final f in files)
          if (isLocalAttachment(f))
            await sendFile(f, 'deliverable')
          else
            ?_fileKeys[f],
      ],
      'description': note,
      if (link.isNotEmpty)
        'content_link': link.startsWith('http') ? link : 'https://$link',
      if (postedOn.isNotEmpty) 'posted_on': postedOn,
    };
    if (!_deliveries.containsKey(campaignId)) await jobs();
    final id = _deliveries[campaignId];
    await (id == null
        ? api.post('/campaigns/$campaignId/deliverables', body)
        : api.patch('/deliverables/$id', body));
  });

  // Money ---------------------------------------------------------------------

  static MoveStatus moveStatus(String s) => switch (s) {
    'completed' || 'paid' || 'released' => MoveStatus.done,
    'failed' || 'rejected' || 'cancelled' || 'expired' => MoveStatus.rejected,
    _ => MoveStatus.pending,
  };

  String referenceOf(String id) =>
      'KRT-${id.replaceAll('-', '').substring(0, 6).toUpperCase()}';

  MoneyMove withdrawalMove(Json w) {
    final at = w.time('created_at');
    final to = w['destination_details'];
    final bank = to is Map ? Json.from(to) : Json();
    final phone = w.str('phone', bank.str('phone'));
    final status = moveStatus(w.str('status'));
    final name = bank.str('bank_name', networkOf(phone));
    return MoneyMove(
      id: w.str('id'),
      kind: MoveKind.withdrawal,
      title: name,
      party: bank.text('account_number') ?? phoneText(phone),
      amount: w.count('amount'),
      day: dayTitle(at),
      date: fullTime(at),
      time: at == null ? '' : clock(at),
      status: status,
      reference: referenceOf(w.str('id')),
      note: switch (status) {
        MoveStatus.done => 'Paid to your $name.',
        MoveStatus.rejected => w.str(
          'rejection_reason',
          'It didn’t go through. The money is back in your balance.',
        ),
        MoveStatus.pending => 'Krietas is checking it.',
      },
    );
  }

  @override
  Future<Wallet> wallet() async {
    final earnings = api.map('/creators/me/earnings');
    final target = api.get('/me/payment-destination');
    final parts = [
      api.list('/creators/me/withdrawals', {'limit': 100}),
      api.list('/escrow/mine'),
      api.list('/payments/mine', {'limit': 200}),
      api.list('/earn/videos/mine'),
    ];
    await Future.wait([earnings, target, ...parts, rates()]);
    final e = await earnings;
    final saved = await target;
    final [out, funds, payments, videos] = await Future.wait(parts);
    Fees.now = Fees.now.copyWith(
      minWithdrawal: e.count('min_withdrawal', Fees.now.minWithdrawal),
    );
    final moves = <(DateTime, MoneyMove)>[
      for (final w in out)
        (w.time('created_at') ?? DateTime.now(), withdrawalMove(w)),
      for (final f in funds)
        if (f.str('status') == 'released')
          (
            f.time('released_at') ?? DateTime.now(),
            _received(
              f.str('id'),
              f.str('campaign_title', 'Campaign'),
              f.str('brand_name', 'Brand'),
              f.count('creator_payout'),
              f.count('amount_total'),
              f.time('released_at'),
              photo: api.link(f.text('brand_logo_url')),
            ),
          ),
      for (final v in videos)
        if (v.time('paid_at') case final at?)
          (
            at,
            _received(
              v.str('id'),
              v.str('campaign_title', 'Create and earn'),
              'Create and earn',
              v.count('earned'),
              v.count('earned'),
              at,
              photo: api.link(
                v.text('thumbnail_url') ?? v.text('campaign_thumbnail_url'),
              ),
            ),
          ),
      for (final p in payments)
        if (p.str('direction') == 'inbound')
          (
            p.time('created_at') ?? DateTime.now(),
            MoneyMove(
              id: p.str('id'),
              kind: MoveKind.payment,
              title: p.str('title', 'Payment'),
              party: p.str('method', 'Mobile money'),
              amount: p.count('amount'),
              gross: p.count('amount'),
              day: dayTitle(p.time('created_at')),
              date: fullTime(p.time('created_at')),
              status: moveStatus(p.str('status')),
              reference: p.str('receipt_number', referenceOf(p.str('id'))),
            ),
          ),
    ]..sort((a, b) => b.$1.compareTo(a.$1));

    // The last six months, as parts of the best one.
    final now = DateTime.now();
    final months = [
      for (var i = 5; i >= 0; i--) DateTime(now.year, now.month - i),
    ];
    final sums = [
      for (final month in months)
        moves
            .where(
              (x) =>
                  x.$2.kind == MoveKind.received &&
                  x.$1.year == month.year &&
                  x.$1.month == month.month,
            )
            .fold(0, (a, x) => a + x.$2.amount),
    ];
    final best = sums.fold(1, (a, b) => a > b ? a : b);
    final to = saved is Map ? Json.from(saved) : Json();
    final kyc = to.isEmpty ? (await api.map('/kyc/me')) : Json();
    final phone = to.str(
      'phone',
      (kyc.child('submission') ?? kyc).child('creator_kyc')?.str('phone') ?? '',
    );
    return Wallet(
      available: e.count('available'),
      held: e.count('in_escrow'),
      total: e.count('lifetime_earnings'),
      onTheWay: e.count('pending_withdrawal'),
      month: sums.last,
      paid: moves
          .where(
            (x) =>
                x.$2.kind == MoveKind.withdrawal &&
                x.$2.status == MoveStatus.done,
          )
          .fold(0, (a, x) => a + x.$2.amount),
      months: [
        for (final (i, month) in months.indexed)
          (monthName(month).substring(0, 3), sums[i] / best),
      ],
      moves: [for (final x in moves) x.$2],
      bank: to.str('method') == 'bank_transfer'
          ? (
              name: to.str('bank_name'),
              holder: to.str('account_name'),
              account: to.str('account_number'),
            )
          : null,
      network: to.str('network', networkOf(phone)),
      phone: phoneText(phone),
    );
  }

  MoneyMove _received(
    String id,
    String title,
    String from,
    int amount,
    int gross,
    DateTime? at, {
    String photo = '',
  }) => MoneyMove(
    id: id,
    kind: MoveKind.received,
    title: title,
    party: from,
    amount: amount,
    gross: gross,
    day: dayTitle(at),
    date: fullTime(at),
    time: at == null ? '' : clock(at),
    photo: photo,
    reference: referenceOf(id),
  );

  /// The same request is never sent twice, also when the first answer got lost.
  String? _request;
  (int, String)? _requestFor;

  @override
  Future<MoneyMove> withdraw(int amount, {String twoStep = ''}) =>
      change(() async {
        final w = await wallet();
        final what = (amount, w.payoutAccount);
        if (_requestFor != what) {
          _requestFor = what;
          _request = uuid();
        }
        final bank = w.bank;
        final Json answer;
        try {
          answer = Json.from(
            await api.post('/creators/me/withdraw', {
              'request_id': _request,
              'amount': amount,
              'payment_method': bank == null ? 'mobile_money' : 'bank_transfer',
              if (bank == null)
                'phone': phoneDigits(w.phone)
              else
                'destination': {
                  'bank_name': bank.name,
                  'account_name': bank.holder,
                  'account_number': bank.account,
                },
              if (twoStep.isNotEmpty) 'totp_code': twoStep,
            }) as Map,
          );
        } on ApiException catch (e) {
          // The API answered, so the next try is a new request.
          if (e.status >= 400 && e.status < 500) _requestFor = null;
          rethrow;
        }
        _requestFor = null;
        final id = answer.str('id', answer.str('withdrawal_id'));
        return (await wallet()).moves.firstWhere(
          (m) => m.id == id,
          orElse: () => withdrawalMove({
            'id': id.isEmpty ? uuid() : id,
            'amount': amount,
            'phone': w.phone,
            'status': 'pending',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          }),
        );
      });

  @override
  Future<void> cancelWithdrawal(String id) =>
      change(() => api.delete('/creators/me/withdrawals/$id'));

  @override
  Future<void> setBank(
    String name,
    String holder,
    String account, {
    String twoStep = '',
  }) => change(
    () => api.put('/me/payment-destination', {
      'method': 'bank_transfer',
      'bank_name': name,
      'account_name': holder,
      'account_number': account,
      if (twoStep.isNotEmpty) 'totp_code': twoStep,
    }),
  );

  @override
  Future<void> setNumber(String network, String phone, {String twoStep = ''}) =>
      change(
        () => api.put('/me/payment-destination', {
          'method': 'mobile_money',
          'network': network,
          'phone': phoneDigits(phone),
          if (twoStep.isNotEmpty) 'totp_code': twoStep,
        }),
      );
}

/// Turns an address of the website into a page of the app.
String appRoute(Role role, String href) {
  final home = switch (role) {
    Role.creator => '/c',
    Role.brand => '/b',
    Role.admin => '/a',
  };
  final uri = Uri.tryParse(href);
  if (uri == null) return home;
  final parts = uri.pathSegments.where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty || parts.first != role.name) return home;
  final page = parts.elementAtOrNull(1) ?? '';
  final id = parts.elementAtOrNull(2);
  final rest = id == null ? '' : '/$id';
  return switch ((role, page)) {
    (_, 'messages' || 'chats') =>
      '$home/chats${id == null
          ? uri.queryParameters['conversation'] == null
                ? ''
                : '/${uri.queryParameters['conversation']}'
          : rest}',
    (Role.creator, 'campaigns') => '/c/campaigns$rest',
    (Role.creator, 'applications') => '/c/applications',
    (Role.creator, 'deliverables') => '/c/work',
    (Role.creator, 'withdrawals') => '/c/earnings',
    (Role.creator, 'earn') => '/c/earn$rest',
    (Role.creator, 'earnings' || 'payments' || 'insights' || 'profile') =>
      '/c/$page',
    (Role.creator, 'reviews' || 'invite') => '/c/$page',
    (Role.brand, 'campaigns') => '/b/campaigns$rest',
    (Role.brand, 'earn') when id == 'videos' && parts.length > 3 =>
      '/b/earn/video/${parts[3]}',
    (Role.brand, 'earn') when id != null => '/b/earn/$id',
    (Role.brand, 'billing') when id != null => '/b/billing/wallet',
    (Role.brand, 'deliverables' || 'billing' || 'payments' || 'profile') =>
      '/b/$page',
    (Role.brand, 'discover' || 'analytics' || 'invite' || 'post') => '/b/$page',
    (Role.admin, 'users') when parts.length > 3 => '/a/users/${parts[3]}',
    (Role.admin, 'users') => '/a/users',
    (Role.admin, 'submissions') => '/a/messages',
    (Role.admin, 'operations') => switch (uri.queryParameters['tab']) {
      'leads' => '/a/leads',
      'knowledge' => '/a/knowledge',
      'analytics' => '/a/ai-reports',
      'routines' || 'workflows' => '/a/agents',
      _ => home,
    },
    (Role.admin, 'earn') when id == 'videos' && parts.length > 3 =>
      '/a/earn/video/${parts[3]}',
    (Role.admin, 'earn') when id != null => '/a/earn/$id',
    (Role.admin, 'campaigns') when uri.queryParameters['tab'] == 'earn' =>
      '/a/earn',
    (Role.admin, 'campaigns') => '/a/campaigns$rest',
    (Role.admin, 'kyc') => '/a/reviews$rest',
    (Role.admin, 'escrow') => '/a/funds$rest',
    (Role.admin, 'emails') when uri.queryParameters['thread'] != null =>
      '/a/email/${Uri.encodeComponent(uri.queryParameters['thread']!)}',
    (Role.admin, 'emails') => '/a/email',
    (
      Role.admin,
      'applications' ||
          'deliverables' ||
          'reviews' ||
          'activity' ||
          'analytics',
    ) =>
      '/a/$page',
    (Role.admin, 'settings') => '/a/settings',
    (Role.admin, 'withdrawals') when id == 'withdraw' || id == 'deposit' =>
      '/a/withdrawals/wallet',
    (Role.admin, 'withdrawals' || 'reports') => '/a/$page$rest',
    (Role.admin, 'transactions' || 'insights') => '/a/$page',
    (_, 'verification') => '$home/verification',
    (_, 'settings') when id == 'kyc' && parts.elementAtOrNull(3) == 'trust' =>
      '$home/badge',
    (_, 'settings') when id == 'kyc' => '$home/verification',
    (_, 'settings') => '$home/settings',
    _ => home,
  };
}
