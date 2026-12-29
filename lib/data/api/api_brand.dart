import '../../domain/models/brand.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/brand_repository.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/your_creators.dart';
import '../uploads/upload.dart';
import 'api_auth.dart';
import 'api_creator.dart';
import 'api_json.dart';
import 'api_store.dart';

/// Everything a brand does: campaigns, hiring, work, money and business.
mixin ApiBrand on ApiStore, ApiAuth, ApiCreator implements BrandRepository {
  static CampaignStage stageOf(String status) => switch (status) {
    'DRAFT' => CampaignStage.draft,
    'OPEN' => CampaignStage.open,
    'IN_PROGRESS' => CampaignStage.progress,
    _ => CampaignStage.closed,
  };

  BrandCampaign brandCampaignFrom(Json c) {
    final stage = stageOf(c.str('status'));
    final day = DateTime.tryParse(c.str('deadline'));
    final posted = c.time('posted_at');
    return BrandCampaign(
      id: c.str('id'),
      campaign: campaignFrom(c),
      stage: stage,
      places: c.count('creators_needed', 1),
      applications: c.count('applicant_count'),
      note: stage == CampaignStage.draft ? 'Not posted' : '',
      daysLeft: day == null ? 0 : (-daysAgo(day)).clamp(0, 999),
      approved: posted == null ? '' : shortDay(posted),
    );
  }

  Future<List<Json>> _mine() => api.list('/campaigns/mine', {'limit': 100});

  @override
  Future<List<BrandCampaign>> brandCampaigns() async => [
    for (final c in await _mine())
      if (stageOf(c.str('status')) != CampaignStage.closed)
        brandCampaignFrom(c),
  ];

  @override
  Future<BrandCampaign?> brandCampaign(String id) async {
    try {
      return brandCampaignFrom(await api.map('/campaigns/$id'));
    } on ApiException catch (e) {
      if (e.status == 404 || e.status == 403) return null;
      rethrow;
    }
  }

  /// Videos waiting for this brand, from the earn part.
  Future<List<NextStep>> earnNext();

  @override
  Future<BrandHomeData> brandHome() async {
    final campaigns = brandCampaigns();
    final works = deliveries();
    final applied = _allProposals();
    final videos = earnNext();
    final people = creators();
    await Future.wait([campaigns, works, applied, videos, people]);
    final running = {for (final c in await campaigns) c.id};
    return BrandHomeData(
      creators: yourCreators(
        hired: [
          for (final p in await applied)
            if (p.hired) p.creator,
        ],
        all: await people,
      ),
      next: [
        for (final d in await works)
          if (d.status == JobStatus.review)
            NextStep(
              'Review the work',
              'From ${d.creator.name}',
              '/b/deliverables/${d.id}',
              photo: d.creator.photo,
              icon: NextIcon.eye,
            ),
        for (final p in await applied)
          // A closed campaign asks for no more money.
          if (p.stage == ProposalStage.accepted &&
              running.contains(p.campaignId))
            NextStep(
              'Fund ${p.creator.name}',
              '${tsh(FundingTotal(p.price).total)} to start',
              '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
              photo: p.creator.photo,
              icon: NextIcon.pay,
            ),
        ...await videos,
      ],
      campaigns: [
        for (final c in await campaigns)
          if (c.stage != CampaignStage.draft) c,
      ],
    );
  }

  // Proposals -----------------------------------------------------------------

  Future<List<Json>> _applications() =>
      api.list('/applications/brand', {'limit': 100});

  Future<List<Proposal>> _proposalsFrom(Iterable<Json> rows) async {
    final funds = api.list('/escrow/mine');
    await Future.wait([funds, rates()]);
    final held = {for (final e in await funds) e.str('application_id'): e};
    return each(rows, (a) async {
      final fund = held[a.str('id')];
      final idea = a.str('proposal');
      final who = await creator(
        a.str('creator_id'),
        name: a.str('creator_name', 'Creator'),
      );
      final at = a.time('applied_at');
      return Proposal(
        id: a.str('id'),
        fundId: fund?.str('id') ?? '',
        campaignId: a.str('campaign_id'),
        creator: who,
        price: fund?.count('amount_total') ?? a.count('price_bid'),
        short: '“${idea.length <= 90 ? idea : '${idea.substring(0, 88)}…'}”',
        idea: idea,
        rating:
            double.tryParse(
              who.stats.where((s) => s.$2 == 'Rating').firstOrNull?.$1 ?? '',
            ) ??
            0,
        age: at == null ? 0 : daysAgo(at),
        pastWork: [
          for (final w in a.rows('past_work'))
            Work(
              api.link(w.text('image_url') ?? w.text('url')),
              '',
              title: w.str('description'),
              link: w.str('url'),
            ),
        ],
        stage: switch (a.str('status')) {
          'REJECTED' => ProposalStage.rejected,
          'PENDING' => ProposalStage.pending,
          _ when fund?.str('status') == 'cancelled' => ProposalStage.rejected,
          _ when fund == null || fund.str('status') == 'initiated' =>
            ProposalStage.accepted,
          _ => ProposalStage.funded,
        },
      );
    });
  }

  Future<List<Proposal>> _allProposals() async => _open(await _applications());

  /// Without the ones that were rejected or cancelled.
  Future<List<Proposal>> _open(List<Json> rows) async => [
    for (final p in await _proposalsFrom([
      for (final a in rows)
        if (a.str('status') != 'REJECTED') a,
    ]))
      if (p.stage != ProposalStage.rejected) p,
  ];

  @override
  Future<List<int>?> proposalAges() async => [
    for (final a in await _applications())
      if (a.time('applied_at') case final at?) daysAgo(at),
  ];

  @override
  Future<List<Proposal>> proposals(String campaignId) async =>
      _open(await api.list('/campaigns/$campaignId/applications'));

  @override
  Future<Proposal?> proposal(String campaignId, String creatorId) async =>
      (await _proposalsFrom([
        for (final a in await api.list('/campaigns/$campaignId/applications'))
          if (a.str('creator_id') == creatorId) a,
      ])).firstOrNull;

  @override
  Future<InvitePlan> invitePlan(BrandCampaign campaign) async {
    final now = await api.map('/operations/campaigns/${campaign.id}');
    final grant = now.child('grant');
    final who = grant?.child('criteria');
    return (
      limit: grant?.count('invite_limit') ?? 0,
      location: who?.str('location') ?? '',
      language: who?.str('language') ?? '',
    );
  }

  @override
  Future<void> saveInvitePlan(BrandCampaign campaign, InvitePlan plan) =>
      change(() async {
        final path = '/operations/campaigns/${campaign.id}';
        // The digest says which version of the brief this belongs to.
        final digest = (await api.map(path)).str('brief_digest');
        await api.write(
          'PUT',
          path,
          body: {
            'invite_limit': plan.limit,
            'location': plan.location.trim(),
            'language': plan.language.trim(),
            'brief_digest': digest,
            'manual_review_remaining_requirements': true,
          },
        );
      });

  @override
  Future<void> invite(Person creator, BrandCampaign campaign) => change(
    () async {
      final chat = Json.from(
        await api.post('/conversations', {'participant_id': creator.id}) as Map,
      );
      await api.write(
        'POST',
        '/conversations/${chat.str('id')}/messages',
        headers: {'Idempotency-Key': uuid()},
        body: {'body': '', 'shared_campaign_id': campaign.id},
      );
    },
  );

  @override
  Future<void> setProposal(Proposal proposal, ProposalStage stage) => change(
    () => api.patch('/applications/${proposal.id}/status', {
      'status': stage == ProposalStage.rejected ? 'REJECTED' : 'ACCEPTED',
    }),
  );

  /// Money only moves through a payment that the person approves on the phone.
  @override
  Future<void> fund(Proposal proposal) =>
      throw UnsupportedError('Fund a project with MobileMoney.funding.');

  // Saving a campaign ---------------------------------------------------------

  /// A page keeps its own name for a campaign until the API has given one.
  final _saved = <String, String>{};

  static final _apiId = RegExp(r'^[0-9a-f]{8}-[0-9a-f-]{27}$');

  @override
  Future<void> deleteCampaign(String id) =>
      change(() => api.delete('/campaigns/${_saved[id] ?? id}'));

  @override
  Future<String> saveCampaign(BrandCampaign campaign) => change(() async {
    final c = campaign.campaign;
    var id =
        _saved[campaign.id] ??
        (_apiId.hasMatch(campaign.id) ? campaign.id : null);
    if (campaign.stage == CampaignStage.closed) {
      await api.post('/campaigns/$id/close');
      return id!;
    }
    final day = parseLongDay(c.deadline);
    final body = {
      'title': c.title,
      'description': c.brief,
      'category': c.category,
      'content_type': c.contentTypes.join(', '),
      'budget_min': c.min,
      'budget_max': c.max,
      if (day != null) 'deadline': isoDay(day),
      'creators_needed': campaign.places,
      'min_followers': int.tryParse(c.minFollowers.replaceAll(',', '')) ?? 0,
      'requirements': c.needs,
      'platforms': [for (final p in c.platforms) p.name],
      if (isLocalAttachment(c.photo)) ...{
        'thumbnail_key': await sendFile(c.photo, 'campaign'),
        'thumbnail_url': await sendPicture(c.photo, 'campaign'),
      },
    };
    if (id == null) {
      final made = Json.from(
        await api.post('/campaigns', {...body, 'status': 'DRAFT'}) as Map,
      );
      id = _saved[campaign.id] = made.str('id');
    } else {
      await api.patch('/campaigns/$id', body);
    }
    // "review" is where a page sends a finished campaign. The API checks it
    // and opens it, or explains what is missing.
    // Changes to one that is already open need no second time.
    if (campaign.stage == CampaignStage.review &&
        (await brandCampaign(id))?.stage == CampaignStage.draft) {
      await api.write(
        'POST',
        '/campaigns/$id/publish',
        wait: const Duration(seconds: 90),
      );
    }
    return id;
  });

  // Work ----------------------------------------------------------------------

  @override
  Future<List<Delivery>> deliveries() async {
    final parts = [
      api.list('/deliverables/brand'),
      api.list('/escrow/mine'),
      _mine(),
    ];
    await Future.wait([...parts, rates()]);
    final [sent, funds, mine] = await Future.wait(parts);
    final prices = {
      for (final e in funds) e.str('id'): e.count('amount_total'),
    };
    final campaigns = {for (final c in mine) c.str('id'): campaignFrom(c)};
    final me = await myId;
    return each(sent, (d) async {
      final who = await creator(
        d.str('creator_id'),
        name: d.str('creator_name', 'Creator'),
      );
      final status = switch (d.str('status')) {
        'APPROVED' => JobStatus.approved,
        'REVISION_REQUESTED' => JobStatus.revision,
        _ => JobStatus.review,
      };
      final files = [for (final f in d.rows('files')) api.link(f.text('url'))];
      final id = d.str('campaign_id');
      final c = campaigns[id] ?? await campaign(id);
      return Delivery(
        id: d.str('id'),
        campaign: c,
        creator: who,
        price: prices[d.str('escrow_id')] ?? 0,
        status: status,
        when: switch (status) {
          JobStatus.approved => 'paid ${daysAgoText(d.time('updated_at'))}',
          JobStatus.revision => 'asked ${daysAgoText(d.time('updated_at'))}',
          _ => 'submitted ${daysAgoText(d.time('submitted_at'))}',
        },
        photo:
            files.where(isPicture).firstOrNull ??
            (c.photo.isEmpty ? who.photo : c.photo),
        files: files,
        version: d.count('version', 1),
        note: d.str('description'),
        link: d.str('content_link', d.str('url')),
        revisionNote: d.str('revision_notes'),
        revisionTopics: d.strings('revision_topics'),
        revisionPhoto: d.text('revision_file_url') == null
            ? null
            : api.link(d.text('revision_file_url')),
        rated: status == JobStatus.approved && await _rated(me, who.id, id),
      );
    });
  }

  Future<bool> _rated(String me, String creatorId, String campaignId) async {
    try {
      return (await api.list('/creators/$creatorId/reviews')).any(
        (r) => r.str('reviewer_id') == me && r.str('campaign_id') == campaignId,
      );
    } on ApiException {
      return false;
    }
  }

  @override
  Future<Delivery?> delivery(String id) async =>
      (await deliveries()).where((d) => d.id == id).firstOrNull;

  @override
  Future<void> askRevision(
    Delivery delivery,
    String note, {
    List<String> topics = const [],
    String? photo,
  }) => change(
    () async => api.post('/deliverables/${delivery.id}/revision', {
      'revision_notes': note,
      'topics': topics,
      if (photo != null && isLocalAttachment(photo))
        'file_key': await sendFile(photo, 'messages'),
    }),
  );

  @override
  Future<void> release(Delivery delivery) =>
      change(() => api.post('/deliverables/${delivery.id}/approve'));

  @override
  Future<void> rate(Delivery delivery, int stars, String review) => change(
    () => api.post('/campaigns/${delivery.campaign.id}/reviews', {
      'reviewee_id': delivery.creator.id,
      'rating': stars,
      if (review.trim().isNotEmpty) 'feedback': review.trim(),
    }),
  );

  @override
  Future<List<Hired>> hired() async {
    final done = <String, int>{};
    for (final e in await api.list('/escrow/mine')) {
      if (!const {
        'initiated',
        'cancelled',
        'refunded',
      }.contains(e.str('status'))) {
        done.update(e.str('creator_id'), (n) => n + 1, ifAbsent: () => 1);
      }
    }
    return each(done.entries, (x) async {
      final who = await creator(x.key);
      final rating = who.stats.where((s) => s.$2 == 'Rating').firstOrNull;
      return Hired(
        who,
        who.photo,
        x.value,
        double.tryParse(rating?.$1 ?? '') ?? 0,
      );
    });
  }

  final _platforms = <String, Set<Platform>>{};

  @override
  Future<List<Person>> creators() async {
    final hired = _hiredIds();
    final found = <Person>[];
    for (final c in await api.all('/creators', {'limit': 50})) {
      final p = creatorPerson(c, er: c.decimal('engagement_rate'));
      _platforms[p.id] = {
        for (final name in (c.child('social') ?? Json()).keys)
          ?platformOf(name),
      };
      found.add(p);
    }
    return trustedFirst(found, hired: await hired);
  }

  /// The order of the list is no reason to show no list.
  Future<Set<String>> _hiredIds() async {
    try {
      return {
        for (final a in await _applications())
          if (!const {'PENDING', 'REJECTED'}.contains(a.str('status')))
            a.str('creator_id'),
      };
    } on Exception {
      return const {};
    }
  }

  @override
  Set<Platform> creatorPlatforms(String personId) =>
      _platforms[personId] ?? const {};

  // Money ---------------------------------------------------------------------

  static const _holding = {
    'funded',
    'in_progress',
    'deliverable_submitted',
    'approved',
    'disputed',
  };

  @override
  Future<BrandWallet> brandWallet() async {
    final bill = api.map('/brands/me/billing');
    final target = api.get('/me/payment-destination');
    final left = api.map('/wallet');
    final parts = [
      api.list('/escrow/mine'),
      api.list('/payments/mine', {'limit': 200}),
      api.all('/earn/campaigns/mine', {'limit': 50}),
      _mine(),
    ];
    await Future.wait([bill, target, left, ...parts, rates()]);
    final saved = await target;
    final [funds, payments, earn, mine] = await Future.wait(parts);
    final held = <String, int>{};
    void hold(String title, int amount) {
      if (amount > 0) {
        held.update(title, (n) => n + amount, ifAbsent: () => amount);
      }
    }

    for (final e in funds) {
      if (_holding.contains(e.str('status'))) {
        hold(e.str('campaign_title', 'Campaign'), e.count('balance_locked'));
      }
    }
    for (final c in earn) {
      final m = c.child('money') ?? Json();
      hold(c.str('title'), m.count('held'));
    }
    final to = saved is Map ? Json.from(saved) : Json();
    final kyc = to.isEmpty ? await api.map('/kyc/me') : Json();
    final phone = to.str(
      'phone',
      (kyc.child('submission') ?? kyc).child('brand_kyc')?.str('phone') ?? '',
    );
    return BrandWallet(
      unused: (await left).count('available'),
      spent: (await bill).count('total_spent'),
      paidOut:
          funds
              .where((e) => e.str('status') == 'released')
              .fold(0, (a, e) => a + e.count('creator_payout')) +
          earn.fold(0, (a, c) => a + (c.child('money')?.count('paid') ?? 0)),
      held: [for (final MapEntry(:key, :value) in held.entries) (key, value)],
      payments: [
        for (final p in payments)
          if (p.str('direction') == 'inbound') _payment(p, funds, earn, mine),
      ],
      network: to.str('network', networkOf(phone)),
      phone: phoneText(phone),
    );
  }

  BrandPayment _payment(
    Json p,
    List<Json> funds,
    List<Json> earn,
    List<Json> mine,
  ) {
    final at = p.time('completed_at') ?? p.time('created_at');
    final amount = p.count('amount');
    final name = p.str('title', 'Payment').replaceFirst('Funding: ', '');
    final fund = funds
        .where(
          (e) =>
              e.str('campaign_title') == name &&
              e.count('brand_total_payment') == amount,
        )
        .firstOrNull;
    final views = p.str('kind').startsWith('earn')
        ? earn.where((c) => c.count('total_paid') == amount).firstOrNull
        : null;
    final campaign = mine.where((c) => c.str('title') == name).firstOrNull;
    return BrandPayment(
      id: p.str('id'),
      title: views?.str('title') ?? name,
      amount: amount,
      day: dayTitle(at),
      time: at == null ? '' : clock(at),
      date: fullTime(at),
      reference: p.str('receipt_number', referenceOf(p.str('id'))),
      network: p.str('method', 'Mobile money'),
      photo: api.link(
        views?.text('thumbnail_url') ?? campaign?.text('thumbnail_url'),
      ),
      status: ApiCreator.moveStatus(p.str('status')),
      lines: fund != null
          ? [
              ('Creator’s price', fund.count('amount_total')),
              ('Project funding fee', fund.count('brand_service_fee')),
              (
                'Checkout fee',
                fund.count('checkout_fee') + fund.count('provider_fee'),
              ),
            ]
          : views != null
          ? [
              (
                '${groupDigits(views.count('views'))} views',
                views.count('budget'),
              ),
              ('Krietas fee', amount - views.count('budget')),
            ]
          : [(name, amount)],
    );
  }

  @override
  Future<void> setBrandNumber(
    String network,
    String phone, {
    String twoStep = '',
  }) => setNumber(network, phone, twoStep: twoStep);

  // The business --------------------------------------------------------------

  static const _kinds = {
    'Sole proprietorship': 'sole_proprietor',
    'Registered company': 'registered_company',
    'Partnership': 'partnership',
    'NGO / Non-profit': 'ngo',
  };

  @override
  Future<Business> business() async {
    final brand = api.map('/brands/me');
    final check = api.map('/kyc/me');
    await Future.wait([brand, check]);
    final b = await brand, kyc = await check;
    readBadgePrice(kyc, Role.brand);
    final d = (kyc.child('submission') ?? kyc).child('brand_kyc') ?? Json();
    return Business(
      type: _kinds.entries
          .firstWhere(
            (k) => k.value == d.str('business_type'),
            orElse: () => _kinds.entries.elementAt(1),
          )
          .key,
      name: d.str('business_name', b.str('name')),
      address: d.str('address', b.str('location')),
      industry: d.str('industry', b.str('industry')),
      email: d.str('email', b.str('email')),
      phone: phoneText(d.str('phone')),
      tin: d.str('tin_number'),
      nida: d.str('nida_number'),
      tinFile: d.text('tax_certificate_document_path'),
      nidaFile: d.text('id_document_path'),
      brela: d.str('business_reg_number'),
      brelaFile: d.text('certificate_document_path'),
      kyc: ApiAuth.kycOf(kyc.str('status')),
      badge: kyc.flag('trusted_verified'),
      instagram: b.child('social')?.str('instagram') ?? '',
      tiktok: b.child('social')?.str('tiktok') ?? '',
    );
  }

  @override
  Future<void> saveBusiness(Business x) => change(() async {
    Future<String?> file(String? ref) async => ref == null
        ? null
        : isLocalAttachment(ref)
        ? await sendFile(ref, 'kyc')
        : ref;
    if (x.kyc == Kyc.review) {
      final brela = await file(x.brelaFile);
      await api.post('/kyc/brand', {
        'business_name': x.name.trim(),
        'email': x.email,
        'phone': phoneDigits(x.phone),
        'address': x.address.trim(),
        'industry': x.industry,
        'business_type': _kinds[x.type] ?? 'registered_company',
        'tin_number': x.tin,
        'nida_number': x.nida,
        'tax_certificate_document_path': await file(x.tinFile),
        'id_document_path': await file(x.nidaFile),
        if (x.brela.isNotEmpty) 'business_reg_number': x.brela,
        'certificate_document_path': ?brela,
      });
    } else {
      await api.patch('/brands/me', {
        if (x.industry.isNotEmpty) 'industry': x.industry,
        if (x.address.isNotEmpty) 'location': x.address,
        if (x.instagram.isNotEmpty || x.tiktok.isNotEmpty)
          'social': {
            if (x.instagram.isNotEmpty) 'instagram': x.instagram.trim(),
            if (x.tiktok.isNotEmpty) 'tiktok': x.tiktok.trim(),
          },
      });
    }
  });
}

/// Files on the web have a long address with the name somewhere inside.
bool isPicture(String url) => RegExp(
  r'\.(jpe?g|png|webp|gif|avif)$',
  caseSensitive: false,
).hasMatch(Uri.tryParse(url)?.path ?? url);
