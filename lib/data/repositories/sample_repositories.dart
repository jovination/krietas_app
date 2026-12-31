import '../../domain/models/brand.dart';
import '../../domain/models/earn.dart';
import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../ui/core/theme/photos.dart';
import '../services/sample_admin.dart';
import '../services/sample_brand.dart';
import '../services/sample_data.dart';
import '../services/sample_earn.dart';
import '../uploads/attachment_store.dart';
import '../uploads/upload.dart';
import 'attachment_records.dart';
import 'demo_mobile_money.dart';
import 'sample_admin_repository.dart';
import 'sample_brand_repository.dart';
import 'sample_earn_repository.dart';
import 'sample_store.dart';

/// Stand-ins used until the app talks to the Krietas API.
/// [delay] imitates the network so loading states can be seen.
class SampleRepositories extends SampleStore
    with SampleEarnRepository, SampleBrandRepository, SampleAdminRepository
    implements AppData, ChatRepository {
  SampleRepositories({
    Duration delay = const Duration(milliseconds: 700),
    List<Job> jobs = Sample.jobs,
    AttachmentStore? attachmentStore,
    this.paymentStatus,
    this.paymentClock,
  }) : _jobs = List.of(jobs),
       super(delay, attachmentStore) {
    if (attachmentStore != null) {
      restoreAttachments(attachmentStore.read());
      attachmentStore.cleanAtStartup();
    }
  }

  @override
  RecordMap attachmentRecords() => {
    ...super.attachmentRecords(),
    'profiles': [
      for (final p in _editedProfiles.values)
        {
          if (p.priceRange case final range?)
            'priceRange': [range.$1, range.$2],
          'id': p.id,
          'photo': p.photo,
          'name': p.name,
          'handle': p.handle,
          'city': p.city,
          'bio': p.bio,
          'website': p.website,
          'portfolio': p.portfolio.map(encodeWork).toList(),
        },
    ],
    if (keepOwner('identity', 'owner', containsDeviceFile(_account.document)))
      'identity': {
        'document': _account.document,
        'legalName': _account.legalName,
        'email': _account.email,
        'phone': _account.phone,
        'nida': _account.nida,
        'kyc': _account.kyc.name,
      },
    'jobs': _jobs
        .map(encodeJob)
        .where((row) => keepOwner('jobs', row['id'], containsDeviceFile(row)))
        .toList(),
    'threads': [
      for (final role in _chats.entries)
        for (final chat in role.value)
          if (keepOwner(
            'threads',
            '${role.key.name}/${chat.id}',
            chat.messages.any((m) => containsDeviceFile([m.photo, m.file])),
          ))
            {
              'role': role.key.name,
              'id': chat.id,
              'messages': chat.messages.map(encodeChatMessage).toList(),
              'last': chat.last,
              'when': chat.when,
              'unread': chat.unread,
            },
    ],
  };

  @override
  void restoreAttachments(RecordMap state) {
    super.restoreAttachments(state);
    for (final p in records(state, 'profiles')) {
      final owner = SampleBrandRepository.allPeople.firstWhere(
        (v) => v.id == p['id'],
      );
      _editedProfiles[owner.id] = owner.edited(
        photo: p['photo'],
        priceRange: p['priceRange'] == null
            ? null
            : (p['priceRange'][0] as int, p['priceRange'][1] as int),
        name: p['name'],
        handle: p['handle'],
        city: p['city'],
        bio: p['bio'],
        website: p['website'],
        portfolio: records(p, 'portfolio').map(decodeWork).toList(),
      );
    }
    final identity = state['identity'];
    if (identity != null) {
      _account = _account.copyWith(
        document: identity['document'],
        legalName: identity['legalName'],
        email: identity['email'],
        phone: identity['phone'],
        nida: identity['nida'],
        kyc: Kyc.values.byName(identity['kyc']),
      );
    }
    final jobs = records(state, 'jobs').map(decodeJob).toList();
    _jobs = [
      ...jobs,
      ..._jobs.where((j) => !jobs.any((saved) => saved.id == j.id)),
    ];
    for (final thread in records(state, 'threads')) {
      final role = Role.values.byName(thread['role']);
      final old = chat(role, thread['id']);
      if (old == null) continue;
      _chats[role] = [
        Chat(
          id: old.id,
          person: old.person,
          about: old.about,
          online: old.online,
          last: thread['last'],
          when: thread['when'],
          unread: thread['unread'],
          messages: records(thread, 'messages').map(decodeChatMessage).toList(),
        ),
        ...chats(role).where((c) => c.id != old.id),
      ];
    }
  }

  @override
  bool get isSample => true;
  @override
  Stream<String> get problems => const Stream.empty();
  @override
  Stream<void> get signedOut => const Stream.empty();
  @override
  Future<String> fileLink(String ref) async => ref;

  @override
  ChatRepository get messages => this;
  @override
  bool get loaded => true;
  @override
  void watch(String? id) {}

  final PaymentStatus Function(String)? paymentStatus;
  final DateTime Function()? paymentClock;
  @override
  late final mobileMoney = DemoMobileMoney(
    statusFor: paymentStatus,
    now: paymentClock,
    recordFunding: recordFunding,
    recordWallet: _recordWallet,
    recordViews: (campaign) {
      if (campaign.byKrietas) {
        putEarn(campaign.copyWith(stage: EarnStage.open, note: ''));
      } else {
        recordViews(campaign);
        putEarn(campaign.copyWith(stage: EarnStage.review, note: 'Sent today'));
      }
      changed();
    },
    grantBadge: (role) {
      if (role == Role.brand) {
        grantBrandBadge();
      } else {
        _account = _account.copyWith(badge: true);
        changed();
      }
    },
  );

  @override
  Set<Platform> creatorPlatforms(String personId) =>
      personId == Sample.jovination.id
      ? {
          for (final a in _accounts.values)
            if (a.connected) a.platform,
        }
      : publicPlatforms(personId);

  final Map<Platform, SocialAccount> _accounts = {
    for (final a in Sample.accounts) a.platform: a,
  };

  @override
  Future<void> sendCode(String email, {String? name}) => after(() {});

  @override
  Future<String?> inviter(String code) async => 'Alice';

  @override
  Future<SignInStep?> signInWithPasskey() =>
      after(() => const SignedIn(Role.creator));

  @override
  Future<bool> addPasskey() => change(() {
    _account = _account.copyWith(
      passkeys: [..._account.passkeys, ('New passkey', '27 Dec 2026')],
    );
    return true;
  });

  final _blocked = <String, String>{};

  @override
  Future<List<Blocked>> blocked() => after(
    () => [
      for (final MapEntry(:key, :value) in _blocked.entries)
        (id: key, name: value),
    ],
  );

  @override
  Future<void> block(String id, String name) =>
      change(() => _blocked[id] = name);

  @override
  Future<void> unblock(String id) => change(() => _blocked.remove(id));

  @override
  Future<SignInStep> checkCode(
    String email,
    String code, {
    String? name,
    String? invitation,
  }) => after(
    () => code.length < 4
        ? const WrongCode()
        : name != null
        ? const NeedsSetup()
        : SignedIn(roleForEmail(email)),
  );

  /// The start of the email picks the account: "brand@…" opens the brand app
  /// and "admin@…" the admin app.
  static Role roleForEmail(String email) => email.startsWith('brand')
      ? Role.brand
      : email.startsWith('admin')
      ? Role.admin
      : Role.creator;

  @override
  Future<SignInStep> checkTwoStep(String code) =>
      after(() => const SignedIn(Role.creator));
  @override
  Future<SignInStep?> resume() async => null;
  @override
  Future<void> chooseRole(Role role) => after(() {});
  @override
  Future<void> finishSetup() => after(() {});
  @override
  Future<void> signOut() => after(() {});

  final _editedProfiles = <String, Person>{};
  Person _team = const Person(
    id: 'krietas-team',
    name: 'Krietas team',
    handle: '',
    photo: Photos.krietasMark,
  );

  @override
  Person ownerProfile(Role role) {
    if (role == Role.admin) return _team;
    final original = role == Role.brand ? Sample.azania : Sample.jovination;
    return _editedProfiles[original.id] ?? original;
  }

  @override
  Future<Person> me(Role role) => after(() => ownerProfile(role));

  @override
  Future<void> editOwner(Role role, Person Function(Person) update) =>
      change(() {
        if (role == Role.admin) {
          throw StateError('No editable public Admin profile.');
        }
        final current = ownerProfile(role);
        final next = update(current);
        if (next.id != current.id || next.isBrand != current.isBrand) {
          throw StateError('Profile mismatch.');
        }
        _editedProfiles[current.id] = next;
      });

  @override
  Future<Person> person(String id) async => (await publicProfile(id)).person;

  @override
  Future<PublicProfile> publicProfile(String id) async => after(() {
    final person =
        _editedProfiles[id] ??
        [...SampleBrandRepository.allPeople, ...Sample.newBrands].firstWhere(
          (p) => p.id == id,
          orElse: () => throw Exception('Public profile unavailable'),
        );
    return PublicProfile(
      person,
      rating: person.isBrand ? null : creatorRating(id),
      completedGigs: person.isBrand ? null : completedGigs(id),
      reviews: id == Sample.jovination.id ? Sample.reviews : const [],
      openCampaigns: person.isBrand
          ? publicCampaigns.where((c) => c.brand.id == id).toList()
          : const [],
      accounts: Sample.accountsOf(person),
      posts: Sample.postsOf(person),
      top: Sample.accountsOf(person).isEmpty
          ? const []
          : Sample.otherPosts.take(2).toList(),
      averageViews: Sample.viewsOf(person),
    );
  });

  @override
  Future<Counts> counts(Role role) => after(
    () => role == Role.admin
        ? adminCounts(
            (_chats[role] ?? const []).where((c) => c.unread > 0).length,
            (_notices[role] ?? const []).where((n) => n.unread).length,
          )
        : Counts(
            chats: (_chats[role] ?? const []).where((c) => c.unread > 0).length,
            notices: (_notices[role] ?? const []).where((n) => n.unread).length,
            work: role == Role.brand
                ? openCampaigns
                : _jobs.where((j) => j.status == JobStatus.pending).length,
            toFix: role == Role.brand
                ? openDeliveries
                : _jobs.where((j) => j.status == JobStatus.revision).length,
          ),
  );

  @override
  Future<List<SocialAccount>> accounts() =>
      after(() => _accounts.values.toList());

  @override
  Future<CreatorInsights> insights() => after(
    () => CreatorInsights(
      accounts: _accounts.values.toList(),
      followers: '34.2K',
      er: '6.8%',
      top: const [
        Work(
          Photos.redPhone,
          '8.4K',
          title: 'Breakfast shoot',
          comments: '212',
        ),
        Work(Photos.goldenHour, '6.1K', title: 'Golden hour', comments: '148'),
      ],
    ),
  );

  @override
  Future<List<AccountPosts>> topPosts() => after(
    () => [
      for (final a in _accounts.values)
        if (a.connected)
          (
            platform: a.platform,
            posts: a.platform == Platform.instagram
                ? Sample.jovination.portfolio
                : Sample.otherPosts,
          ),
    ],
  );

  @override
  Future<SocialAccount> connect(Platform platform, String handle) => after(() {
    final (f, e) = switch (platform) {
      Platform.instagram => ('24.8K', '7.1%'),
      Platform.tiktok => ('9.4K', '6.2%'),
      Platform.youtube => ('2.1K', '4.8%'),
    };
    return _accounts[platform] = SocialAccount(
      platform,
      handle: handle,
      followers: f,
      er: e,
    );
  });

  @override
  Future<SocialAccount> refresh(Platform platform) =>
      after(() => _accounts[platform]!);

  @override
  Future<void> remove(Platform platform) =>
      after(() => _accounts[platform] = SocialAccount(platform));

  @override
  Future<CreatorHomeData> creatorHome() => after(
    () => CreatorHomeData(
      stories: [
        for (final s in Sample.creatorHome.stories)
          Story(
            s.person,
            campaignId: s.campaignId,
            shortName: s.shortName,
            fresh: s.fresh && !_seen.contains(s.person.id),
          ),
      ],
      next: Sample.creatorHome.next,
      feed: Sample.creatorHome.feed,
      newBrands: Sample.newBrands,
    ),
  );

  final _seen = <String>{};

  @override
  Future<void> seeStories(String brandId) async {
    if (_seen.add(brandId)) changed();
  }

  @override
  Future<List<Campaign>> open() => after(() => publicCampaigns);

  @override
  Future<Campaign> byId(String id) => after(
    () => [...publicCampaigns, ...Sample.allCampaigns].firstWhere(
      (c) => c.id == id,
      orElse: () => throw Exception('Campaign unavailable'),
    ),
  );

  List<Job> _jobs;
  Wallet _wallet = Sample.wallet;
  final Map<Role, List<Notice>> _notices = {
    Role.creator: Sample.creatorNotices,
    Role.brand: SampleBrand.notices,
    Role.admin: SampleAdmin.notices,
  };
  final Map<Role, List<Chat>> _chats = {
    Role.creator: Sample.creatorChats,
    Role.brand: SampleBrand.chats,
    Role.admin: SampleAdmin.chats,
  };

  @override
  Future<List<Notice>> notices(Role role) =>
      after(() => _notices[role] ?? const []);

  @override
  Future<void> readNotice(Role role, Notice notice) async {
    if (!notice.unread) return;
    _notices[role] = [
      for (final n in _notices[role] ?? const <Notice>[])
        identical(n, notice) ? n.read() : n,
    ];
    changed();
  }

  @override
  Future<void> readNotices(Role role) => change(
    () => _notices[role] = [
      for (final n in _notices[role] ?? <Notice>[]) n.read(),
    ],
  );

  @override
  Future<void> clearNotice(Role role, Notice notice) => change(
    () => _notices[role] = [
      for (final n in _notices[role] ?? <Notice>[])
        if ((n.title, n.sub, n.route) !=
            (notice.title, notice.sub, notice.route))
          n,
    ],
  );

  @override
  Future<void> clearNotices(Role role) =>
      change(() => _notices[role] = const []);

  @override
  Future<List<Person>> people([String name = '']) => after(
    () => [
      for (final p in {...SampleBrandRepository.allPeople, ...Sample.newBrands})
        if (p.name.toLowerCase().contains(name.toLowerCase()))
          _editedProfiles[p.id] ?? p,
    ],
  );

  Account _account = Sample.account;

  @override
  Future<Account> account() => after(() {
    final check = verificationFor(Sample.jovination.id);
    return _account.copyWith(
      kyc: check?.kyc,
      reviewReason: check?.reason ?? '',
    );
  });

  @override
  Future<void> submitVerification(Account account) => change(() {
    _account = account.copyWith(kyc: Kyc.review, reviewReason: '');
    resubmitCreator(ownerProfile(Role.creator), _account, _accounts.values);
  });

  @override
  Future<void> saveBusiness(Business business) async {
    await super.saveBusiness(business);
    if (business.kyc == Kyc.review) {
      resubmitBusiness(ownerProfile(Role.brand), business);
      changed();
    }
  }

  @override
  Future<void> saveAccount(Account account) => change(() => _account = account);

  @override
  Future<void> seen(Role role, String id) async {
    final all = _chats[role] ?? const <Chat>[];
    final key = chat(role, id)?.id;
    if (!all.any((c) => c.id == key && c.unread > 0)) return;
    _chats[role] = [for (final c in all) c.id == key ? c.seen() : c];
    changed();
  }

  @override
  Future<List<GrowthTip>> tips() => after(() => SampleEarn.tips);

  @override
  Future<void> rename(Role role, String name) => role == Role.admin
      ? change(() => _team = _team.edited(name: name))
      : editOwner(role, (p) => p.edited(name: name));
  @override
  Future<void> changeLegalName(String name) =>
      change(() => _account = _account.copyWith(legalName: name));
  @override
  Future<void> sendEmailCode(String email) => after(() {});
  @override
  Future<void> changeEmail(String email, String code, {String twoStep = ''}) =>
      change(() => _account = _account.copyWith(email: email));
  @override
  Future<String> setupKey() => after(() => 'KRIETAS-SETUP-KEY');
  static const _backup = [
    'K7QM-2XPA',
    'R4TN-8WLC',
    'J9DV-6HFE',
    'B3YS-5GUK',
    'M8CP-1ZRT',
    'X2LH-7NQW',
  ];
  @override
  Future<List<String>> turnOnTwoStep(String code) => change(() {
    _account = _account.copyWith(twoStep: true);
    return _backup;
  });
  @override
  Future<List<String>> newBackupCodes(String code) => after(() => _backup);
  @override
  Future<void> turnOffTwoStep(String code) =>
      change(() => _account = _account.copyWith(twoStep: false));
  @override
  Future<void> removePasskey(int index) => change(
    () => _account = _account.copyWith(
      passkeys: [..._account.passkeys]..removeAt(index),
    ),
  );
  @override
  Future<void> sendDeleteCode() => after(() {});
  @override
  Future<void> deleteAccount(
    String email,
    String code, {
    String twoStep = '',
  }) => after(() {});

  @override
  Future<Invites> invites(Role role) => after(
    () => role == Role.brand
        ? SampleEarn.brandInvites.withLinks(_account.links)
        : SampleEarn.creatorInvites.withLinks(_account.links),
  );
  @override
  Future<String> makeLink(String place, String use, String name) => change(() {
    final from =
        '${place.toLowerCase()}-${use.toLowerCase().replaceAll(' ', '-')}';
    final url = 'https://krietas.com/c/jovination?from=$from';
    _account = _account.copyWith(
      links: [
        TrackedLink(
          place,
          use.toLowerCase(),
          '0 visits · 0 joined · 0 verified',
          name: name.trim(),
        ),
        ..._account.links,
      ],
    );
    return url;
  });
  @override
  Future<void> removeLink(TrackedLink link) => change(
    () => _account = _account.copyWith(
      links: _account.links.where((l) => l != link).toList(),
    ),
  );
  @override
  Future<void> contactSupport(String topic, String email, String message) =>
      after(() {});
  @override
  Future<void> report(
    String id,
    String reason,
    String words, {
    bool campaign = false,
  }) => after(() {});

  @override
  Future<List<Review>> reviews() => after(() => Sample.reviews);

  @override
  Future<List<Job>> jobs() => after(() => _jobs);

  @override
  Future<Job?> job(String campaignId) =>
      after(() => _jobs.where((j) => j.campaign.id == campaignId).firstOrNull);

  @override
  Future<void> apply(
    Campaign campaign,
    int price,
    String idea, {
    List<String> pastWork = const [],
  }) => change(() {
    if (_jobs.any((job) => job.campaign.id == campaign.id)) {
      throw StateError('A proposal already exists for this campaign.');
    }
    _jobs = [
      Job(
        id: 'new-${campaign.id}',
        campaign: campaign,
        price: price,
        idea: idea,
        pastWork: List.unmodifiable(pastWork),
        status: JobStatus.pending,
        when: 'sent just now',
      ),
      ..._jobs,
    ];
  });

  @override
  Future<void> submit(
    String campaignId,
    List<String> files, {
    String note = '',
    String postedOn = '',
    String link = '',
  }) => change(() {
    final job = _jobs.where((j) => j.campaign.id == campaignId).firstOrNull;
    if (job == null || !job.acceptsFiles || files.isEmpty) {
      throw StateError('Submission unavailable.');
    }
    final version = job.status == JobStatus.revision
        ? job.version + 1
        : job.version;
    recordCreatorFiles(job, ownerProfile(Role.creator), files, note, link);
    _jobs = [
      for (final j in _jobs)
        j.campaign.id == campaignId
            ? j.copyWith(
                status: JobStatus.review,
                when: version > 1
                    ? 'version $version sent today'
                    : 'sent today',
                files: List.unmodifiable(files),
                version: version,
                earlier: j.status == JobStatus.revision
                    ? List.unmodifiable([...j.earlier, j.files])
                    : j.earlier,
                postedOn: postedOn,
                note: note,
                link: link,
              )
            : j,
    ];
  });

  final Map<Role, Wallet> _unused = {};

  Wallet _unusedOf(Role role) => _unused[role] ?? Sample.brandUnused;

  void _recordWallet(Role role, int amount, String title) {
    final moves = _unusedOf(role).moves, into = amount > 0;
    _putUnused(role, -amount, [
      MoneyMove(
        id: 'demo-${moves.length}',
        kind: into ? MoveKind.deposit : MoveKind.spent,
        title: title,
        party: into ? 'Mobile money' : 'Paid from the wallet',
        amount: amount.abs(),
        gross: into ? amount + Deposits.fee(amount) : 0,
        day: 'Today',
        date: '27 Dec 2026, 14:02',
        reference: 'KRT-000${420 + moves.length}',
      ),
      ...moves,
    ], onTheWay: 0);
    changed();
  }

  /// Takes [amount] out of what can be used.
  void _putUnused(
    Role role,
    int amount,
    List<MoneyMove> moves, {
    int? onTheWay,
  }) {
    final w = _unusedOf(role);
    _unused[role] = Wallet(
      available: w.available - amount,
      held: w.held,
      total: w.total,
      month: 0,
      paid: w.paid,
      onTheWay: w.onTheWay + (onTheWay ?? amount),
      months: const [],
      moves: moves,
      bank: w.bank,
      network: w.network,
      phone: w.phone,
    );
  }

  @override
  Future<BrandWallet> brandWallet() async {
    final w = await super.brandWallet();
    return BrandWallet(
      spent: w.spent,
      paidOut: w.paidOut,
      held: w.held,
      payments: w.payments,
      unused: _unusedOf(Role.brand).available,
      network: w.network,
      phone: w.phone,
    );
  }

  @override
  Future<Wallet> unusedMoney(Role role) => after(() => _unusedOf(role));

  @override
  Future<MoneyMove> withdrawUnused(
    Role role,
    int amount,
    PayTo to, {
    String twoStep = '',
  }) => change(() {
    final w = _unusedOf(role);
    final problem = Withdrawals.problem(amount, w.available);
    if (problem != null) throw StateError(problem);
    final move = _demoWithdrawal(w.to(to), amount);
    _putUnused(role, amount, [move, ...w.moves]);
    return move;
  });

  @override
  Future<void> cancelUnused(Role role, String id) => change(() {
    final moves = _unusedOf(role).moves;
    final m = moves
        .where((m) => m.id == id && m.status == MoveStatus.pending)
        .firstOrNull;
    if (m != null) {
      _putUnused(role, -m.amount, [
        for (final x in moves)
          if (x.id != id) x,
      ]);
    }
  });

  Wallet _copy({
    int? available,
    int? onTheWay,
    List<MoneyMove>? moves,
    ({String name, String holder, String account})? bank,
    bool mobile = false,
    String? network,
    String? phone,
  }) => Wallet(
    available: available ?? _wallet.available,
    held: _wallet.held,
    total: _wallet.total,
    month: _wallet.month,
    paid: _wallet.paid,
    months: _wallet.months,
    onTheWay: onTheWay ?? _wallet.onTheWay,
    moves: moves ?? _wallet.moves,
    bank: mobile ? null : bank ?? _wallet.bank,
    network: network ?? _wallet.network,
    phone: phone ?? _wallet.phone,
  );

  @override
  Future<Wallet> wallet() => after(() => _wallet);

  int _withdrawalSequence = 0;
  @override
  Future<MoneyMove> withdraw(int amount, {String twoStep = ''}) => change(() {
    final problem = Withdrawals.problem(amount, _wallet.available);
    if (problem != null) throw StateError(problem);
    final move = _demoWithdrawal(_wallet, amount);
    _wallet = _copy(
      available: _wallet.available - amount,
      onTheWay: _wallet.onTheWay + amount,
      moves: [move, ..._wallet.moves],
    );
    return move;
  });

  MoneyMove _demoWithdrawal(Wallet from, int amount) {
    final now = (paymentClock?.call() ?? DateTime.now()).toLocal();
    final time =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final sequence = ++_withdrawalSequence;
    return MoneyMove(
      id: 'demo-w-$sequence',
      kind: MoveKind.withdrawal,
      title: from.payoutProvider,
      party: from.payoutAccount,
      amount: amount,
      day: 'Today',
      date: '${longDay(now)}, $time',
      time: time,
      reference: 'DEMO-WD-$sequence',
      status: MoveStatus.pending,
      note: 'Demo request. No money moves.',
    );
  }

  @override
  Future<void> cancelWithdrawal(String id) => change(() {
    final m = _wallet.moves
        .where(
          (m) =>
              m.id == id &&
              m.kind == MoveKind.withdrawal &&
              m.status == MoveStatus.pending,
        )
        .firstOrNull;
    if (m == null) return;
    _wallet = _copy(
      available: _wallet.available + m.amount,
      onTheWay: _wallet.onTheWay - m.amount,
      moves: _wallet.moves.where((x) => x.id != id).toList(),
    );
  });

  @override
  Future<void> setNumber(String network, String phone, {String twoStep = ''}) =>
      change(
        () => _wallet = _copy(network: network, phone: phone, mobile: true),
      );

  @override
  Future<void> setBank(
    String name,
    String holder,
    String account, {
    String twoStep = '',
  }) => change(
    () => _wallet = _copy(bank: (name: name, holder: holder, account: account)),
  );

  @override
  List<Chat> chats(Role role) => [
    for (final c in _chats[role] ?? const <Chat>[])
      c.copyWith(blocked: _blocked.containsKey(c.person.id)),
  ];

  @override
  Chat? chat(Role role, String id) {
    final thread = chats(role)
        .where((c) => c.id == id || c.person.id == id)
        .firstOrNull;
    if (thread != null) return thread;
    final person = SampleBrandRepository.allPeople
        .where((p) => p.id == id)
        .firstOrNull;
    return person == null
        ? null
        : Chat(id: id, person: person, last: '', when: '', messages: const []);
  }

  @override
  Future<void> send(Role role, String id, ChatMessage message) async {
    final c = chat(role, id);
    if (c != null) await update(role, c.id, [...c.messages, message]);
  }

  @override
  Future<void> update(Role role, String id, List<ChatMessage> messages) async {
    final all = _chats[role] ?? const <Chat>[];
    final old = chat(role, id);
    if (old == null) return;
    final text = messages.lastOrNull;
    _chats[role] = [
      old.copyWith(
        unread: 0,
        last: text == null
            ? ''
            : text.photo != null
            ? 'Photo'
            : text.file != null
            ? fileWords('Attachment: ${text.text}')
            : text.text,
        when: 'Now',
        messages: messages,
      ),
      ...all.where((c) => c.id != old.id),
    ];
    changed();
  }
}
