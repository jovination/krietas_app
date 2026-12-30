import '../../domain/models/models.dart';
import '../../ui/core/theme/photos.dart';

/// The people, campaigns and numbers used in the Figma design.
abstract final class Sample {
  static const account = Account(
    email: 'designer@jovinshija.tech',
    phone: '+255 612 345 678',
    legalName: 'Jovination Shija',
    nida: '19851213-12345-00001-12',
    document: 'nida-card.jpg',
    passkeys: [('This phone', '27 Dec 2026'), ('Chrome on Mac', '4 Dec 2026')],
    alerts: {
      'In the app',
      'Email',
      'Push',
      'Campaigns and proposals',
      'Work and revisions',
      'Payments and withdrawals',
      'Messages',
    },
    apps: {'ChatGPT'},
    links: [
      TrackedLink('Instagram', 'bio', '64 visits · 8 joined · 3 verified'),
      TrackedLink('WhatsApp', 'group', '41 visits · 5 joined · 3 verified'),
      TrackedLink('TikTok', 'bio', '23 visits · 1 joined · 0 verified'),
    ],
  );

  static const accounts = [
    SocialAccount(
      Platform.instagram,
      handle: '@jovination',
      followers: '24.8K',
      er: '7.1%',
    ),
    SocialAccount(
      Platform.tiktok,
      handle: '@jovination',
      followers: '9.4K',
      er: '6.2%',
    ),
    SocialAccount(Platform.youtube),
  ];

  static double _followers(Person p) =>
      double.tryParse(
        p.stats
                .where((s) => s.$2 == 'Followers' && s.$1.endsWith('K'))
                .firstOrNull
                ?.$1
                .replaceFirst('K', '') ??
            '',
      ) ??
      0;

  static String _k(double n) =>
      '${n.toStringAsFixed(n < 10 ? 1 : 0).replaceFirst('.0', '')}K';

  /// Instagram and TikTok of a creator, which add up to their followers.
  static List<SocialAccount> accountsOf(Person p) {
    if (p.id == jovination.id) {
      return accounts.where((a) => a.connected).toList();
    }
    final all = _followers(p);
    final er = double.tryParse(p.er?.replaceFirst('%', '') ?? '');
    if (p.isBrand || all == 0 || er == null) return const [];
    return [
      SocialAccount(
        Platform.instagram,
        handle: p.handle,
        followers: _k(all * .73),
        er: '$er%',
      ),
      SocialAccount(
        Platform.tiktok,
        handle: p.handle,
        followers: _k(all * .27),
        er: '${(er - .5).toStringAsFixed(1)}%',
      ),
    ];
  }

  static List<AccountPosts> postsOf(Person p) => accountsOf(p).isEmpty
      ? const []
      : [
          (platform: Platform.instagram, posts: p.portfolio),
          (platform: Platform.tiktok, posts: otherPosts),
        ];

  static String? viewsOf(Person p) => accountsOf(p).isEmpty
      ? null
      : '${(_followers(p) * .329).toStringAsFixed(1)}K';

  static const jovination = Person(
    priceRange: (200000, 700000),
    makes: ['Food', 'Tech', 'Fashion'],
    id: 'jovination',
    name: 'Jovination',
    handle: '@jovination',
    photo: Photos.jovination,
    verified: true,
    city: 'Dar es Salaam',
    about: 'Food and tech',
    bio: 'I film food, street style and everyday tech in Dar.',
    stats: [('34.2K', 'Followers'), ('6.8%', 'ER'), ('4.9', 'Rating')],
    portfolio: [
      Work(
        Photos.reach,
        '2.4K',
        title: 'Breakfast at my mum’s house',
        comments: '132',
      ),
      Work(Photos.limeCase, '1.2K', title: 'Lime case', comments: '86'),
      Work(Photos.laptop, '864', title: 'Desk tour', comments: '41'),
      Work(Photos.watch, '3.1K', title: 'Golden hour', comments: '210'),
    ],
  );
  static const otherPosts = [
    Work(Photos.redPhone, '8.4K', title: 'Breakfast shoot', comments: '212'),
    Work(Photos.goldenHour, '6.1K', title: 'Golden hour', comments: '148'),
    Work(Photos.funkyPhone, '3.2K', title: 'Funky phone', comments: '97'),
    Work(Photos.friends, '1.8K', title: 'Rooftop evening', comments: '54'),
  ];

  static const alice = Person(
    id: 'alice',
    name: 'Alice',
    handle: '@alice',
    photo: Photos.alice,
    verified: true,
    city: 'Arusha',
    about: 'Beauty and travel',
    bio: 'Skincare and weekend trips from Arusha. I shoot, edit and voice everything myself.',
    makes: ['Beauty', 'Travel'],
    priceRange: (200000, 700000),
    stats: [('56K', 'Followers'), ('7.4%', 'ER'), ('18', 'Gigs done')],
    portfolio: [
      Work(Photos.skincare, '2.4K'),
      Work(Photos.alice, '1.2K'),
      Work(Photos.fourPhones, '864'),
      Work(Photos.limeCase, '3.1K'),
    ],
  );
  static const azania = Person(
    id: 'azania',
    name: 'Azania Foods',
    handle: 'Food & Beverage',
    photo: Photos.krietasMark,
    cover: Photos.redPhone,
    verified: true,
    isBrand: true,
    website: 'azaniafoods.co.tz',
    bio: 'We make breakfast flour and snacks for families across Tanzania.',
    stats: [
      ('TSH 24.6M', 'Budget spent'),
      ('12', 'Campaigns'),
      ('31', 'Hired creators'),
      ('4.8', 'Rating'),
    ],
  );
  static const kariakoo = Person(
    id: 'kariakoo',
    name: 'Kariakoo Mobile',
    handle: 'Electronics',
    photo: Photos.funkyPhone,
    verified: true,
    isBrand: true,
    bio: 'Phones and accessories, delivered the same day in Dar.',
    website: 'kariakoomobile.co.tz',
    stats: [
      ('TSH 7.8M', 'Budget spent'),
      ('5', 'Campaigns'),
      ('19', 'Hired creators'),
      ('4.6', 'Rating'),
    ],
  );
  static const zanzibar = Person(
    id: 'zanzibar',
    name: 'Zanzibar Stays',
    handle: 'Travel',
    photo: Photos.goldenHour,
    verified: true,
    isBrand: true,
    bio: 'Small beach stays run by families in Zanzibar.',
    website: 'zanzibarstays.co.tz',
    stats: [
      ('TSH 9.2M', 'Budget spent'),
      ('8', 'Campaigns'),
      ('14', 'Hired creators'),
      ('4.9', 'Rating'),
    ],
  );
  static const caseBar = Person(
    id: 'case-bar',
    name: 'Case Bar',
    handle: 'Accessories',
    photo: Photos.limeCase,
    isBrand: true,
    bio: 'Phone cases made in Dar es Salaam.',
    website: 'casebar.co.tz',
    stats: [
      ('TSH 1.9M', 'Budget spent'),
      ('3', 'Campaigns'),
      ('5', 'Hired creators'),
      ('4.4', 'Rating'),
    ],
  );
  static const joJackson = Person(
    id: 'jo-jackson',
    name: 'Jo Jackson',
    handle: '@jojackson',
    photo: Photos.joJackson,
    city: 'Dar es Salaam',
    about: 'Fashion',
    stats: [('12.8K', 'Followers'), ('5.9%', 'ER'), ('6', 'Gigs done')],
    portfolio: [
      Work(Photos.handbags, '1.1K'),
      Work(Photos.tote, '940'),
      Work(Photos.joJackson, '2.0K'),
      Work(Photos.friends, '720'),
    ],
  );
  static const joel = Person(
    id: 'joel',
    name: 'Joel M',
    handle: '@joelm',
    photo: Photos.joel,
    city: 'Mwanza',
    about: 'Street style',
    stats: [('8.1K', 'Followers'), ('8.2%', 'ER'), ('4', 'Gigs done')],
    portfolio: [
      Work(Photos.joel, '1.4K'),
      Work(Photos.fourPhones, '610'),
      Work(Photos.friends, '880'),
      Work(Photos.tote, '540'),
    ],
  );
  static const joyce = Person(
    id: 'joyce',
    name: 'Joyce A',
    handle: '@joycea',
    photo: Photos.joyce,
    city: 'Arusha',
    about: 'Beauty',
    stats: [('56K', 'Followers'), ('6.4%', 'ER'), ('15', 'Gigs done')],
    portfolio: [
      Work(Photos.skincare, '3.3K'),
      Work(Photos.joyce, '4.1K'),
      Work(Photos.neema, '1.9K'),
      Work(Photos.coffee, '1.2K'),
    ],
  );
  static const people = [
    jovination,
    joJackson,
    joel,
    joyce,
    alice,
    azania,
    kariakoo,
    zanzibar,
    caseBar,
  ];

  static const brands = [azania, kariakoo, zanzibar, caseBar, ...newBrands];

  static const ramadan = Campaign(
    id: 'ramadan',
    contentTypes: ['Video', 'Story'],
    title: 'Ramadan breakfast stories',
    brand: azania,
    photo: Photos.redPhone,
    min: 200000,
    max: 600000,
    closes: '12 Jan',
    category: 'Food',
    creators: 3,
    deadline: '12 Jan 2027',
    brief: 'Show how your family breaks the fast with Azania flour. Warm light, real kitchen, your own voice in Swahili. One 30 to 45 second video and three stories.',
    needs: [
      'Film in Swahili',
      'Show the product in the first 5 seconds',
      'Tag @azaniafoods',
    ],
  );
  static const funky = Campaign(
    id: 'funky-phone',
    contentTypes: ['Video'],
    title: 'Funky phone launch',
    brand: kariakoo,
    photo: Photos.funkyPhone,
    min: 150000,
    max: 400000,
    closes: '18 Jan',
    category: 'Tech',
    deadline: '18 Jan 2027',
    minFollowers: '5,000',
    brief: 'Unbox the phone in one take and share three things you would use it for every day.',
    needs: [
      'Film the unboxing in one take',
      'Show the screen turned on',
      'Tag @kariakoomobile',
    ],
  );
  static const ocean = Campaign(
    id: 'ocean',
    contentTypes: ['Video', 'Photo'],
    title: 'Weekend by the ocean',
    brand: zanzibar,
    photo: Photos.goldenHour,
    min: 300000,
    max: 900000,
    closes: '25 Jan',
    category: 'Travel',
    platforms: [Platform.instagram],
    deadline: '25 Jan 2027',
    brief: 'Stay two nights in Nungwi and film what a slow weekend looks like.',
    needs: [
      'Two nights in Nungwi',
      'One video and three photos',
      'Tag @zanzibarstays',
    ],
  );
  static const caseSwap = Campaign(
    id: 'case-swap',
    contentTypes: ['Video'],
    title: 'Case swap challenge',
    brand: caseBar,
    photo: Photos.fourPhones,
    min: 100000,
    max: 200000,
    closes: '20 Dec',
    deadline: '20 Dec 2026',
    creators: 4,
    minFollowers: '5,000',
    category: 'Tech',
    brief: 'Swap your phone case three times in one video and show the one you would keep.',
    needs: ['Show all three cases', 'Keep it under 30 seconds', 'Tag @casebar'],
  );
  static const limeCase = Campaign(
    id: 'lime-case',
    title: 'Lime case unboxing',
    brand: caseBar,
    photo: Photos.limeCase,
    min: 150000,
    max: 300000,
    closes: '4 Jan',
    deadline: '4 Jan 2027',
    category: 'Tech',
    brief: 'Open the box, show the grip and drop it once.',
    needs: ['Show the grip on the side', 'Tag @casebar'],
  );
  static const goldenHour = Campaign(
    id: 'golden-hour',
    contentTypes: ['Photo'],
    title: 'Golden hour set',
    brand: zanzibar,
    photo: Photos.goldenHour,
    min: 500000,
    max: 700000,
    closes: '20 Dec',
    deadline: '18 Dec 2026',
    category: 'Travel',
    brief: 'Six photos at sunset with our guests.',
    needs: ['Six photos', 'Tag @zanzibarstays'],
  );
  static const slowSunday = Campaign(
    id: 'slow-sunday',
    contentTypes: ['Video'],
    title: 'Slow Sunday mornings',
    brand: azania,
    photo: Photos.coffee,
    min: 150000,
    max: 350000,
    closes: '20 Jan',
    deadline: '20 Jan 2027',
    category: 'Food',
    platforms: [Platform.tiktok],
    followers: '5,000+ followers',
    minFollowers: '5,000',
    brief: 'Film a quiet morning that starts with something you baked. Natural sound, no voiceover.',
    needs: [
      'One 20 to 30 second video',
      'Keep the natural sound',
      'Tag @azaniafoods',
    ],
  );
  static const familyTable = Campaign(
    id: 'family-table',
    contentTypes: ['Video'],
    title: 'Family table challenge',
    brand: azania,
    photo: Photos.friends,
    min: 250000,
    max: 500000,
    closes: '28 Jan',
    deadline: '28 Jan 2027',
    category: 'Food',
    platforms: [Platform.instagram],
    creators: 4,
    brief: 'Get everyone at your table to share one family recipe. Loud, warm and unscripted.',
    needs: [
      'At least three people on camera',
      'Name the recipe in the caption',
      'Tag @azaniafoods',
    ],
  );
  static const rooftop = Campaign(
    id: 'rooftop',
    contentTypes: ['Video', 'Photo'],
    title: 'Rooftop with friends',
    brand: zanzibar,
    photo: Photos.community,
    min: 200000,
    max: 450000,
    closes: '2 Feb',
    deadline: '2 Feb 2027',
    category: 'Travel',
    platforms: [Platform.instagram],
    creators: 3,
    followers: '5,000+ followers',
    minFollowers: '5,000',
    brief: 'Bring your friends to our Stone Town rooftop for sunset. Show the view, the food and the laughs.',
    needs: [
      'Film at sunset',
      'One video and three photos',
      'Tag @zanzibarstays',
    ],
  );

  /// Brands that joined this week.
  static const newBrands = [
    Person(
      id: 'zuri-skin',
      name: 'Zuri Skin',
      handle: '@zuriskin',
      photo: Photos.joyce,
      verified: true,
      isBrand: true,
      city: 'Arusha',
      about: 'Skincare · today',
      bio: 'Skincare made in Arusha.',
      website: 'zuriskin.co.tz',
      stats: [
        ('TSH 0', 'Budget spent'),
        ('0', 'Campaigns'),
        ('0', 'Hired creators'),
        ('New', 'Rating'),
      ],
    ),
    Person(
      id: 'saa-watches',
      name: 'Saa Watches',
      handle: '@saawatches',
      photo: Photos.watch,
      verified: true,
      isBrand: true,
      city: 'Dar es Salaam',
      about: 'Watches · yesterday',
      bio: 'Everyday watches, sold in Dar es Salaam.',
      website: 'saawatches.co.tz',
      stats: [
        ('TSH 0', 'Budget spent'),
        ('0', 'Campaigns'),
        ('0', 'Hired creators'),
        ('New', 'Rating'),
      ],
    ),
    Person(
      id: 'pamoja-wear',
      name: 'Pamoja Wear',
      handle: '@pamojawear',
      photo: Photos.jack,
      verified: true,
      isBrand: true,
      city: 'Mwanza',
      about: 'Clothing · 2 days ago',
      bio: 'Shirts and knitwear cut in Mwanza.',
      website: 'pamojawear.co.tz',
      stats: [
        ('TSH 0', 'Budget spent'),
        ('0', 'Campaigns'),
        ('0', 'Hired creators'),
        ('New', 'Rating'),
      ],
    ),
  ];
  static const campaigns = [
    ramadan,
    funky,
    ocean,
    slowSunday,
    familyTable,
    rooftop,
  ];
  static const allCampaigns = [
    ramadan,
    funky,
    ocean,
    slowSunday,
    familyTable,
    rooftop,
    caseSwap,
    limeCase,
    goldenHour,
  ];

  static const jobs = [
    Job(
      id: '1',
      campaign: ramadan,
      price: 450000,
      status: JobStatus.accepted,
      when: 'sent 2 days ago',
      idea: 'My mum and I film breakfast every weekend. I would shoot this at home in Sinza, with two versions of the hook.',
    ),
    Job(
      id: '2',
      campaign: funky,
      price: 300000,
      status: JobStatus.pending,
      when: 'sent 3 days ago',
    ),
    Job(
      id: '3',
      campaign: ocean,
      price: 650000,
      status: JobStatus.pending,
      when: 'sent 5 days ago',
    ),
    Job(
      id: '4',
      campaign: caseSwap,
      price: 200000,
      status: JobStatus.notChosen,
      when: 'sent 2 weeks ago',
    ),
    Job(
      id: '5',
      campaign: limeCase,
      price: 300000,
      status: JobStatus.revision,
      when: 'due 4 Jan',
      change: 'Love the opening. Please show the grip on the side for a second longer and add our tag in the caption.',
      files: ['Version 1'],
    ),
    Job(
      id: '6',
      campaign: goldenHour,
      price: 650000,
      status: JobStatus.approved,
      when: 'paid 18 Dec',
      files: ['golden-hour.zip'],
    ),
  ];

  /// What creators did not use of campaigns that are over.
  static const brandUnused = Wallet(
    available: 400000,
    held: 700000,
    total: 1050000,
    month: 0,
    paid: 450000,
    onTheWay: 200000,
    months: [],
    moves: [
      MoneyMove(
        id: 'u1',
        kind: MoveKind.withdrawal,
        title: 'M-Pesa',
        party: '+255 612 345 678',
        amount: 200000,
        day: 'Today',
        date: '27 Dec 2026, 09:12',
        time: '09:12',
        reference: 'WD-000420',
        status: MoveStatus.pending,
        note: 'Krietas is checking it.',
      ),
      MoneyMove(
        id: 'breakfast-friends',
        kind: MoveKind.received,
        title: 'Breakfast',
        party: 'Not used by creators',
        amount: 600000,
        day: '20 December',
        date: '20 Dec 2026, 10:00',
      ),
      MoneyMove(
        id: 'u3',
        kind: MoveKind.deposit,
        title: 'Deposit',
        party: '+255 612 345 678',
        amount: 450000,
        gross: 456750,
        day: '2 December',
        date: '2 Dec 2026, 16:20',
        reference: 'KRT-000361',
      ),
      MoneyMove(
        id: 'u2',
        kind: MoveKind.withdrawal,
        title: 'Airtel Money',
        party: '+255 612 345 678',
        amount: 450000,
        day: '28 November',
        date: '28 Nov 2026, 16:20',
        reference: 'WD-000361',
      ),
    ],
  );

  static const wallet = Wallet(
    available: 427500,
    held: 285000,
    total: 1942000,
    month: 1045000,
    paid: 750000,
    onTheWay: 0,
    months: [
      ('Jul', .22),
      ('Aug', .3),
      ('Sep', .26),
      ('Oct', .44),
      ('Nov', .58),
      ('Dec', .95),
    ],
    moves: [
      MoneyMove(
        id: 'm1',
        kind: MoveKind.received,
        title: 'Ramadan breakfast stories',
        party: 'Azania Foods',
        amount: 427500,
        gross: 450000,
        day: 'Today',
        date: '27 Dec 2026, 09:12',
        time: '09:12',
        photo: Photos.redPhone,
      ),
      MoneyMove(
        id: 'w1',
        kind: MoveKind.withdrawal,
        title: 'M-Pesa',
        party: '+255 612 345 678',
        amount: 300000,
        day: '20 December',
        date: '20 Dec 2026, 11:40',
        reference: 'WD-000398',
        note: 'Paid to your M-Pesa.',
      ),
      MoneyMove(
        id: 'p1',
        kind: MoveKind.payment,
        title: 'Verified badge',
        party: 'M-Pesa',
        amount: 10150,
        gross: 10000,
        day: '20 December',
        date: '20 Dec 2026, 14:02',
        reference: 'KRT-000000',
      ),
      MoneyMove(
        id: 'm2',
        kind: MoveKind.received,
        title: 'Golden hour set',
        party: 'Zanzibar Stays',
        amount: 617500,
        gross: 650000,
        day: '18 December',
        date: '18 Dec 2026, 10:40',
        time: '10:40',
        photo: Photos.goldenHour,
      ),
      MoneyMove(
        id: 'w2',
        kind: MoveKind.withdrawal,
        title: 'Airtel Money',
        party: '+255 612 345 678',
        amount: 450000,
        day: '2 December',
        date: '2 Dec 2026, 08:15',
        reference: 'WD-000371',
        note: 'Paid to your Airtel Money.',
      ),
      MoneyMove(
        id: 'w3',
        kind: MoveKind.withdrawal,
        title: 'M-Pesa',
        party: '+255 612 345 678',
        amount: 80000,
        day: '28 November',
        date: '28 Nov 2026, 10:22',
        reference: 'WD-000366',
        status: MoveStatus.rejected,
        note: 'The name on this number didn’t match yours. The money is back in your balance.',
      ),
    ],
  );

  static const creatorChats = [
    Chat(
      id: 'azania',
      person: azania,
      last: 'Perfect. Keep the laugh in.',
      when: '09:12',
      unread: 2,
      online: true,
      about: 'You work together',
      messages: [
        ChatMessage('Hi Jovination! We think you’d be great for this.'),
        ChatMessage(
          '',
          campaign: ramadan,
          campaignRoute: '/c/campaigns/ramadan',
        ),
        ChatMessage('Asante! I’ll send a proposal today.', mine: true),
        ChatMessage('', photo: Photos.reach, mine: true, liked: true),
        ChatMessage('Perfect. Keep the laugh in.'),
      ],
    ),
    Chat(
      id: 'case-bar',
      person: caseBar,
      last: 'Please show the grip for longer.',
      when: '08:40',
      unread: 1,
      online: true,
      about: 'You work together',
      messages: [
        ChatMessage('Hi Jovination! The first cut looks good.'),
        ChatMessage(
          '',
          campaign: limeCase,
          campaignLabel: 'Campaign',
          campaignRoute: '/c/work/lime-case',
        ),
        ChatMessage('Asante! What should I change?', mine: true),
        ChatMessage('', photo: Photos.limeCase, mine: true, liked: true),
        ChatMessage('Please show the grip for longer.'),
      ],
    ),
    Chat(
      id: 'zanzibar',
      person: zanzibar,
      last: 'Thank you! Payout is on its way.',
      when: 'Yesterday',
      about: 'You worked together',
      messages: [
        ChatMessage('Hi Jovination! We love the golden hour set.'),
        ChatMessage(
          '',
          campaign: goldenHour,
          campaignLabel: 'Campaign',
          campaignRoute: '/c/work/golden-hour',
        ),
        ChatMessage('Asante! Happy you like it.', mine: true),
        ChatMessage('', photo: Photos.goldenHour, mine: true, liked: true),
        ChatMessage('Thank you! Payout is on its way.'),
      ],
    ),
    Chat(
      id: 'kariakoo',
      person: kariakoo,
      last: 'Can you share your price?',
      when: 'Tue',
      about: 'You applied',
      messages: [
        ChatMessage('Hi Jovination! Your unboxings are great.'),
        ChatMessage(
          '',
          campaign: funky,
          campaignRoute: '/c/campaigns/funky-phone',
        ),
        ChatMessage('Asante! I just applied.', mine: true),
        ChatMessage('Can you share your price?'),
      ],
    ),
  ];

  static const creatorNotices = [
    Notice(
      NoticeKind.accepted,
      'Azania Foods accepted your proposal',
      'Ramadan breakfast stories · 9 min',
      Photos.krietasMark,
      'Open',
      '/c/work/ramadan',
      unread: true,
      needsAction: true,
    ),
    Notice(
      NoticeKind.secured,
      'Project funds are secured',
      'You can start making your content · 8 min',
      Photos.krietasMark,
      'View',
      '/c/work/ramadan',
      unread: true,
      face: NoticeFace.square,
    ),
    Notice(
      NoticeKind.message,
      'New message from Azania',
      'Perfect. Keep the laugh in. · 1 h',
      Photos.krietasMark,
      'Reply',
      '/c/chats/azania',
      unread: true,
    ),
    Notice(
      NoticeKind.money,
      'TSH 427,500 is in your balance',
      'The brand released your payout · Yesterday',
      Photos.krietasMark,
      'View',
      '/c/earnings',
      today: false,
      face: NoticeFace.square,
    ),
    Notice(
      NoticeKind.revision,
      'Case Bar asked for a revision',
      'Lime case unboxing · Yesterday',
      Photos.limeCase,
      'Fix',
      '/c/work/lime-case',
      needsAction: true,
      today: false,
    ),
    Notice(
      NoticeKind.review,
      'Zanzibar Stays left a review',
      '5 stars on Golden hour set · 2 d',
      Photos.goldenHour,
      'Read',
      '/c/reviews',
      today: false,
    ),
  ];

  static const reviews = [
    Review(
      'Golden hour set',
      'Zanzibar Stays',
      Photos.goldenHour,
      5,
      'Golden light, on time, and lovely with our guests.',
    ),
    Review(
      'Lime case unboxing',
      'Case Bar',
      Photos.limeCase,
      5,
      'Strong opening. Took feedback well.',
    ),
  ];

  static const creatorHome = CreatorHomeData(
    stories: [
      Story(azania, fresh: true, shortName: 'Azania', campaignId: 'ramadan'),
      Story(
        kariakoo,
        fresh: true,
        shortName: 'Kariakoo',
        campaignId: 'funky-phone',
      ),
      Story(zanzibar, shortName: 'Zanzibar', campaignId: 'ocean'),
      Story(caseBar, campaignId: 'case-swap'),
    ],
    next: [
      NextStep('TSH 427,500', 'Ready to withdraw', '/c/withdraw'),
      NextStep(
        'Lime case unboxing',
        'One change to make',
        '/c/work/lime-case',
        photo: Photos.limeCase,
        icon: NextIcon.edit,
      ),
    ],
    feed: [
      CampaignItem(ramadan),
      SectionItem(HomeSection.earn),
      SectionItem(HomeSection.tips),
      SectionItem(HomeSection.newBrands),
      CampaignItem(rooftop),
      SectionItem(HomeSection.share),
      CampaignItem(funky),
    ],
  );
}
