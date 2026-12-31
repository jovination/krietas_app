import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/brand_repository.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/find_creators.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/your_creators.dart';
import '../services/sample_brand.dart';
import '../services/sample_data.dart';
import 'attachment_records.dart';
import 'sample_store.dart';

mixin SampleBrandRepository on SampleStore implements BrandRepository {
  List<BrandCampaign> _campaigns = SampleBrand.campaigns;
  List<Proposal> _proposals = SampleBrand.proposals;
  List<Delivery> _deliveries = SampleBrand.deliveries;
  List<Hired> _hired = SampleBrand.hired;
  BrandWallet _brandWallet = SampleBrand.wallet;
  Business _business = SampleBrand.business;

  @override
  RecordMap attachmentRecords() => {
    ...super.attachmentRecords(),
    'campaigns': _campaigns
        .map(encodeBrandCampaign)
        .where(
          (row) => keepOwner('campaigns', row['id'], containsDeviceFile(row)),
        )
        .toList(),
    'deliveries': _deliveries
        .map(encodeDelivery)
        .where(
          (row) => keepOwner('deliveries', row['id'], containsDeviceFile(row)),
        )
        .toList(),
    if (keepOwner(
      'business',
      'owner',
      containsDeviceFile([
        _business.tinFile,
        _business.nidaFile,
        _business.brelaFile,
      ]),
    ))
      'business': encodeBusiness(_business),
  };

  @override
  void restoreAttachments(RecordMap state) {
    super.restoreAttachments(state);
    final campaigns = records(
      state,
      'campaigns',
    ).map(decodeBrandCampaign).toList();
    _campaigns = [
      ...campaigns,
      ..._campaigns.where((c) => !campaigns.any((s) => s.id == c.id)),
    ];
    for (final campaign in campaigns) {
      syncBrandCampaign(campaign);
    }
    final deliveries = records(
      state,
      'deliveries',
    ).map(decodeDelivery).toList();
    _deliveries = [
      ...deliveries,
      ..._deliveries.where((d) => !deliveries.any((s) => s.id == d.id)),
    ];
    if (state['business'] != null) {
      _business = decodeBusiness(state['business']);
    }
  }

  int get openCampaigns => _campaigns
      .where(
        (c) =>
            c.stage != CampaignStage.draft && c.stage != CampaignStage.closed,
      )
      .length;
  int get openDeliveries =>
      _deliveries.where((d) => d.status != JobStatus.approved).length;

  /// Videos waiting for this brand in Create and earn.
  List<NextStep> earnNext(String brandId);

  @override
  Future<BrandHomeData> brandHome() => after(
    () => BrandHomeData(
      creators: yourCreators(
        hired: [
          for (final p in _proposals)
            if (p.hired) p.creator,
        ],
        all: SampleBrand.home.creators,
      ),
      next: [
        for (final d in _deliveries)
          if (d.status == JobStatus.review)
            NextStep(
              'Review the work',
              'From ${d.creator.name}',
              '/b/deliverables/${d.id}',
              photo: d.creator.photo,
              icon: NextIcon.eye,
            ),
        for (final p in _proposals)
          if (p.stage == ProposalStage.accepted &&
              _campaigns.any(
                (c) => c.id == p.campaignId && c.stage != CampaignStage.closed,
              ))
            NextStep(
              'Fund ${p.creator.name}',
              '${tsh(p.cost.total)} to start',
              '/b/campaigns/${p.campaignId}/fund/${p.creator.id}',
              photo: p.creator.photo,
              icon: NextIcon.pay,
            ),
        ...earnNext(Sample.azania.id),
      ],
      campaigns: _campaigns
          .where(
            (c) =>
                c.stage == CampaignStage.open ||
                c.stage == CampaignStage.progress,
          )
          .toList(),
    ),
  );

  @override
  Future<List<BrandCampaign>> brandCampaigns() => after(
    () => _campaigns.where((c) => c.stage != CampaignStage.closed).toList(),
  );

  @override
  Future<BrandCampaign?> brandCampaign(String id) =>
      after(() => _campaigns.where((c) => c.id == id).firstOrNull);

  @override
  Future<List<Proposal>> proposals(String campaignId) => after(
    () => _proposals
        .where(
          (p) =>
              p.campaignId == campaignId && p.stage != ProposalStage.rejected,
        )
        .toList(),
  );

  @override
  Future<Proposal?> proposal(String campaignId, String creatorId) => after(
    () => _proposals
        .where((p) => p.campaignId == campaignId && p.creator.id == creatorId)
        .firstOrNull,
  );

  void syncBrandCampaign(BrandCampaign campaign);

  void applyOwnedDecision(BrandCampaign campaign) {
    _campaigns = [
      for (final c in _campaigns)
        c.id == campaign.id
            ? c.copyWith(stage: campaign.stage, note: campaign.note)
            : c,
    ];
  }

  @override
  Future<String> saveCampaign(BrandCampaign campaign) => change(() {
    if (campaign.stage == CampaignStage.draft) {
      keepOwner('campaigns', campaign.id, true);
    }
    final known = _campaigns.any((c) => c.id == campaign.id);
    _campaigns = known
        ? [for (final c in _campaigns) c.id == campaign.id ? campaign : c]
        : [campaign, ..._campaigns];
    syncBrandCampaign(campaign);
    return campaign.id;
  });

  @override
  Future<void> deleteCampaign(String id) =>
      change(() => _campaigns = _campaigns.where((c) => c.id != id).toList());

  void _put(Proposal p, ProposalStage stage) => _proposals = [
    for (final x in _proposals)
      x.campaignId == p.campaignId && x.creator.id == p.creator.id
          ? x.at(stage)
          : x,
  ];

  @override
  Future<InvitePlan> invitePlan(BrandCampaign campaign) async => (
    limit: campaign.inviting ? 10 : 0,
    location: 'Dar es Salaam',
    language: 'Swahili',
  );

  @override
  Future<void> saveInvitePlan(BrandCampaign campaign, InvitePlan plan) =>
      saveCampaign(campaign.copyWith(inviting: plan.limit > 0));

  @override
  Future<void> invite(Person creator, BrandCampaign campaign) async {}

  @override
  Future<void> setProposal(Proposal proposal, ProposalStage stage) =>
      change(() => _put(proposal, stage));

  @override
  Future<void> setBrandNumber(
    String network,
    String phone, {
    String twoStep = '',
  }) => change(
    () => _brandWallet = BrandWallet(
      spent: _brandWallet.spent,
      paidOut: _brandWallet.paidOut,
      held: _brandWallet.held,
      payments: _brandWallet.payments,
      unused: _brandWallet.unused,
      network: network,
      phone: phone,
    ),
  );

  BrandWallet _wallet({
    int spent = 0,
    int paidOut = 0,
    List<(String, int)>? held,
    BrandPayment? payment,
  }) => BrandWallet(
    spent: _brandWallet.spent + spent,
    paidOut: _brandWallet.paidOut + paidOut,
    held: held ?? _brandWallet.held,
    payments: [?payment, ..._brandWallet.payments],
    network: _brandWallet.network,
    phone: _brandWallet.phone,
  );

  List<(String, int)> _heldPlus(String title, int amount) {
    final known = _brandWallet.held.any((h) => h.$1 == title);
    return [
      for (final h in _brandWallet.held)
        if (h.$1 != title) h else if (h.$2 + amount > 0) (title, h.$2 + amount),
      if (!known && amount > 0) (title, amount),
    ];
  }

  String _title(String campaignId) =>
      _campaigns.firstWhere((c) => c.id == campaignId).campaign.title;

  @override
  Future<void> fund(Proposal proposal) => after(() => recordFunding(proposal));

  void grantBrandBadge() {
    _business = _business.copyWith(badge: true);
    changed();
  }

  void recordFunding(Proposal proposal) {
    final current = _proposals
        .where(
          (p) =>
              p.campaignId == proposal.campaignId &&
              p.creator.id == proposal.creator.id,
        )
        .firstOrNull;
    if (current == null || current.stage != ProposalStage.accepted) return;
    _put(proposal, ProposalStage.funded);
    final t = FundingTotal(proposal.price);
    final title = _title(proposal.campaignId);
    _brandWallet = _wallet(
      spent: t.total,
      held: _heldPlus(title, proposal.price),
      payment: BrandPayment(
        id: 'fund-${proposal.campaignId}-${proposal.creator.id}',
        title: title,
        amount: t.total,
        day: 'Today',
        time: '14:02',
        date: '27 Dec 2026, 14:02',
        reference: 'KRT-000412',
        photo: _campaigns
            .firstWhere((c) => c.id == proposal.campaignId)
            .campaign
            .photo,
        lines: [
          ('Creator’s price', proposal.price),
          ('Project funding fee', t.fundingFee),
          ('Checkout fee', t.checkoutFee),
        ],
      ),
    );
    changed();
  }

  void recordViews(EarnCampaign campaign) {
    final t = FundingTotal(campaign.budget);
    _brandWallet = _wallet(
      spent: t.total,
      held: _heldPlus(campaign.title, campaign.budget),
      payment: BrandPayment(
        id: 'earn-${campaign.id}',
        title: campaign.title,
        amount: t.total,
        day: 'Today',
        time: '14:02',
        date: '27 Dec 2026, 14:02',
        reference: 'KRT-000413',
        photo: campaign.photo,
        lines: [
          ('${groupDigits(campaign.views)} views', campaign.budget),
          ('Krietas fee', t.fundingFee),
          ('Checkout fee', t.checkoutFee),
        ],
      ),
    );
  }

  @override
  Future<List<Delivery>> deliveries() => after(() => _deliveries);

  @override
  Future<Delivery?> delivery(String id) =>
      after(() => _deliveries.where((d) => d.id == id).firstOrNull);

  void _putDelivery(Delivery d) =>
      _deliveries = [for (final x in _deliveries) x.id == d.id ? d : x];

  void recordCreatorFiles(
    Job job,
    Person creator,
    List<String> files,
    String note,
    String link,
  ) {
    final delivery = _deliveries
        .where(
          (d) =>
              d.creator.id == creator.id &&
              d.campaign.id == job.campaign.id &&
              d.campaign.brand.id == job.campaign.brand.id,
        )
        .firstOrNull;
    if (delivery == null || delivery.status == JobStatus.approved) return;
    _putDelivery(
      delivery.copyWith(
        files: List.unmodifiable(files),
        status: JobStatus.review,
        version: delivery.version + 1,
        when: 'submitted today',
        note: note,
        link: link,
      ),
    );
  }

  @override
  Future<void> askRevision(
    Delivery delivery,
    String note, {
    List<String> topics = const [],
    String? photo,
  }) => change(() {
    final current = _deliveries
        .where((d) => d.id == delivery.id && d.status == JobStatus.review)
        .firstOrNull;
    if (current != null) {
      _putDelivery(
        current.copyWith(
          status: JobStatus.revision,
          when: 'asked today',
          revisionNote: note,
          revisionTopics: List.unmodifiable(topics),
          revisionPhoto: photo,
        ),
      );
    }
  });

  @override
  Future<void> release(Delivery delivery) => change(() {
    if (!_deliveries.any(
      (d) => d.id == delivery.id && d.status == JobStatus.review,
    )) {
      return;
    }
    _putDelivery(
      delivery.copyWith(status: JobStatus.approved, when: 'paid today'),
    );
    _brandWallet = _wallet(
      paidOut: CreatorSplit(delivery.price).receives,
      held: _heldPlus(delivery.campaign.title, -delivery.price),
    );
  });

  @override
  Future<void> rate(Delivery delivery, int stars, String review) => change(() {
    _putDelivery(delivery.copyWith(rated: true));
    if (!_hired.any((h) => h.person.id == delivery.creator.id)) {
      _hired = [
        ..._hired,
        Hired(delivery.creator, delivery.photo, 1, stars.toDouble()),
      ];
    }
  });

  @override
  Future<List<int>?> proposalAges() => after(() => null);
  @override
  Future<List<Hired>> hired() => after(() => _hired);

  @override
  Future<CreatorPage> creators([
    CreatorSearch search = everyCreator,
    String? after,
  ]) => this.after(() {
    final found = pickCreators(
      trustedFirst(
        SampleBrand.creators,
        hired: {
          for (final p in _proposals)
            if (p.hired) p.creator.id,
        },
      ),
      search,
      creatorPlatforms,
    );
    return (people: found, total: found.length, next: null);
  });

  Set<Platform> creatorPlatforms(String personId);

  @override
  Future<BrandWallet> brandWallet() => after(() => _brandWallet);

  @override
  Future<Business> business() => after(() => _business);

  @override
  Future<void> saveBusiness(Business business) =>
      change(() => _business = business);

  List<Campaign> get publicCampaigns => [
    for (final c in _campaigns)
      if (c.stage == CampaignStage.open) c.campaign,
    for (final c in Sample.campaigns)
      if (!_campaigns.any((owned) => owned.id == c.id)) c,
  ];

  double? creatorRating(String id) =>
      _hired.where((h) => h.person.id == id).firstOrNull?.rating;

  static List<Person> get allPeople =>
      {...Sample.people, ...SampleBrand.creators}.toList();
}
