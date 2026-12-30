import '../../domain/models/brand.dart';
import '../../domain/models/models.dart';
import '../../ui/core/theme/photos.dart';
import 'sample_data.dart';

/// The brand side of the sample data.
abstract final class SampleBrand {
  static const neema = Person(
    id: 'neema',
    name: 'Neema',
    handle: '@neema',
    photo: Photos.hero,
    verified: true,
    city: 'Dar es Salaam',
    about: 'Lifestyle',
    stats: [('41K', 'Followers'), ('6.1%', 'ER'), ('11', 'Gigs done')],
    portfolio: [
      Work(Photos.hero, '5.1K'),
      Work(Photos.coffee, '1.8K'),
      Work(Photos.friends, '2.2K'),
      Work(Photos.tote, '1.0K'),
    ],
  );
  static const zuhura = Person(
    id: 'zuhura',
    name: 'Zuhura',
    handle: '@zuhura',
    photo: Photos.neema,
    verified: true,
    city: 'Zanzibar',
    about: 'Food and beauty',
    stats: [('22K', 'Followers'), ('8.0%', 'ER'), ('9', 'Gigs done')],
    portfolio: [
      Work(Photos.neema, '2.7K'),
      Work(Photos.skincare, '1.6K'),
      Work(Photos.goldenHour, '3.0K'),
      Work(Photos.coffee, '980'),
    ],
  );
  static const ben = Person(
    id: 'ben',
    name: 'Ben',
    handle: '@ben',
    photo: Photos.ben,
    city: 'Dar es Salaam',
    about: 'Street food',
    stats: [('9.8K', 'Followers'), ('9.1%', 'ER'), ('5', 'Gigs done')],
    portfolio: [
      Work(Photos.ben, '1.3K'),
      Work(Photos.friends, '760'),
      Work(Photos.coffee, '1.1K'),
      Work(Photos.fourPhones, '640'),
    ],
  );
  static const jack = Person(
    id: 'jack',
    name: 'Jack',
    handle: '@jack',
    photo: Photos.jack,
    city: 'Arusha',
    about: 'Fashion and tech',
    stats: [('17K', 'Followers'), ('5.6%', 'ER'), ('7', 'Gigs done')],
    portfolio: [
      Work(Photos.jack, '1.9K'),
      Work(Photos.laptop, '820'),
      Work(Photos.limeCase, '1.2K'),
      Work(Photos.funkyPhone, '2.4K'),
    ],
  );

  static const creators = [
    Sample.alice,
    Sample.jovination,
    neema,
    zuhura,
    Sample.joyce,
    jack,
    ben,
    Sample.joJackson,
    Sample.joel,
  ];

  static const lunchbox = Campaign(
    id: 'lunchbox',
    contentTypes: ['Video'],
    title: 'Lunchbox week',
    brand: Sample.azania,
    photo: Photos.tote,
    min: 200000,
    max: 600000,
    closes: '12 Jan',
    category: 'Food',
    deadline: '4 Jan 2027',
    brief: 'Pack three lunchboxes in one morning with Azania snacks.',
    needs: [
      'Film in Swahili',
      'Show the product in the first 5 seconds',
      'Tag @azaniafoods',
    ],
  );
  static const porridge = Campaign(
    id: 'porridge',
    title: 'Morning porridge',
    brand: Sample.azania,
    photo: Photos.goldenHour,
    min: 150000,
    max: 400000,
    closes: '20 Jan',
    category: 'Food',
    creators: 1,
    deadline: '20 Jan 2027',
    brief: 'A slow morning with warm porridge.',
  );
  static const snack = Campaign(
    id: 'snack',
    contentTypes: ['Video'],
    title: 'Snack swap',
    brand: Sample.azania,
    photo: Photos.fourPhones,
    min: 100000,
    max: 300000,
    closes: '30 Jan',
    category: 'Food',
    creators: 4,
    deadline: '30 Jan 2027',
    brief: 'Swap snacks with four friends and film their faces.',
    needs: ['Film in Swahili'],
  );
  static const coconut = Campaign(
    id: 'coconut',
    title: 'Coconut morning',
    brand: Sample.azania,
    photo: Photos.neema,
    min: 200000,
    max: 400000,
    closes: '10 Dec',
    category: 'Food',
    creators: 1,
    deadline: '18 Dec 2026',
  );

  static const campaigns = [
    BrandCampaign(
      id: 'ramadan',
      campaign: Sample.ramadan,
      stage: CampaignStage.open,
      places: 3,
      applications: 24,
      approved: '24 Dec',
    ),
    BrandCampaign(
      id: 'lunchbox',
      campaign: lunchbox,
      stage: CampaignStage.progress,
      places: 2,
      applications: 38,
      note: 'Waiting for changes',
      daysLeft: 8,
      approved: '10 Dec',
    ),
    BrandCampaign(
      id: 'porridge',
      campaign: porridge,
      stage: CampaignStage.review,
      note: 'Sent today',
    ),
    BrandCampaign(
      id: 'snack',
      campaign: snack,
      stage: CampaignStage.draft,
      places: 4,
      note: 'Not posted',
    ),
  ];

  static const proposals = [
    Proposal(
      campaignId: 'ramadan',
      creator: Sample.jovination,
      price: 450000,
      rating: 4.9,
      age: 2,
      short: '“My mum and I film breakfast every weekend. Two versions of the hook.”',
      idea: 'My mum and I film breakfast every weekend. I would shoot this at home in Sinza, with two versions of the hook for you to choose from.',
      stage: ProposalStage.funded,
    ),
    Proposal(
      campaignId: 'ramadan',
      creator: Sample.alice,
      price: 520000,
      rating: 4.9,
      age: 1,
      short: '“I would make it a three-part story, one for each evening.”',
      idea: 'I would make it a three-part story, one for each evening, with the last one at my grandmother’s table in Arusha.',
      stage: ProposalStage.accepted,
    ),
    Proposal(
      campaignId: 'ramadan',
      creator: ben,
      price: 300000,
      rating: 4.6,
      short: '“Street breakfast at sunrise, shot in Kariakoo.”',
      idea: 'Street breakfast at sunrise, shot in Kariakoo. Real people, real plates, one take.',
    ),
    Proposal(
      campaignId: 'lunchbox',
      creator: Sample.alice,
      price: 350000,
      rating: 4.9,
      short: '“Three lunchboxes, one morning.”',
      idea: 'Three lunchboxes, one morning. The last shot shows the logo.',
      stage: ProposalStage.funded,
    ),
    Proposal(
      campaignId: 'lunchbox',
      creator: jack,
      price: 350000,
      rating: 4.7,
      short: '“Lunch at my desk, five days in a row.”',
      idea: 'Lunch at my desk, five days in a row, one short clip each day.',
      stage: ProposalStage.funded,
    ),
  ];

  static const deliveries = [
    Delivery(
      id: 'ramadan-jovination',
      campaign: Sample.ramadan,
      creator: Sample.jovination,
      price: 450000,
      status: JobStatus.review,
      when: 'version 2',
      version: 2,
      photo: Photos.reach,
      note: 'Two hooks inside. The second one starts with my mum laughing.',
    ),
    Delivery(
      id: 'lunchbox-alice',
      campaign: lunchbox,
      creator: Sample.alice,
      price: 350000,
      status: JobStatus.revision,
      when: 'due 4 Jan',
      photo: Photos.tote,
      cover: Photos.alice,
      note: 'Three lunchboxes, one morning. The last shot shows the logo.',
    ),
    Delivery(
      id: 'coconut-zuhura',
      campaign: coconut,
      creator: zuhura,
      price: 300000,
      status: JobStatus.approved,
      when: 'paid 20 Dec',
      photo: Photos.neema,
    ),
  ];

  static const hired = [
    Hired(Sample.jovination, Photos.reach, 3, 4.9),
    Hired(Sample.alice, Photos.alice, 2, 4.9),
    Hired(ben, Photos.ben, 1, 4.6),
    Hired(jack, Photos.jack, 1, 4.7),
  ];

  static const wallet = BrandWallet(
    spent: 4800000,
    paidOut: 3600000,
    held: [('Lunchbox week', 700000), ('Ramadan breakfast stories', 450000)],
    payments: [
      BrandPayment(
        id: 'b1',
        title: 'Ramadan breakfast',
        amount: 502425,
        day: 'Today',
        time: '14:02',
        date: '27 Dec 2026, 14:02',
        reference: 'KRT-000000',
        photo: Photos.redPhone,
        lines: [
          ('Creator’s price', 450000),
          ('Project funding fee', 45000),
          ('Checkout fee', 7425),
        ],
      ),
      BrandPayment(
        id: 'b2',
        title: 'Lunchbox week',
        amount: 781550,
        day: '18 December',
        date: '18 Dec 2026, 10:14',
        reference: 'KRT-000388',
        photo: Photos.tote,
        lines: [
          ('Creators’ price', 700000),
          ('Project funding fee', 70000),
          ('Checkout fee', 11550),
        ],
      ),
      BrandPayment(
        id: 'b3',
        title: 'Ramadan breakfast',
        amount: 502425,
        day: '12 December',
        date: '12 Dec 2026, 09:40',
        reference: 'KRT-000371',
        network: 'Mixx by Yas',
        photo: Photos.redPhone,
        status: MoveStatus.rejected,
        lines: [
          ('Creator’s price', 450000),
          ('Project funding fee', 45000),
          ('Checkout fee', 7425),
        ],
      ),
      BrandPayment(
        id: 'b4',
        title: 'Verified badge',
        amount: 50750,
        day: '2 December',
        date: '2 Dec 2026, 16:20',
        reference: 'KRT-000340',
        lines: [('Verified badge', 50000), ('Checkout fee', 750)],
      ),
    ],
  );

  static const business = Business(
    name: 'Azania Foods Limited',
    address: 'Mikocheni, Dar es Salaam',
    email: 'hello@azaniafoods.co.tz',
    instagram: '@azaniafoods',
    phone: '+255 612 345 678',
    tin: '123-456-789',
    nida: '19851213-12345-00001-12',
    tinFile: 'tin-certificate.pdf',
    nidaFile: 'owner-nida.jpg',
  );

  static const chats = [
    Chat(
      id: 'jovination',
      person: Sample.jovination,
      last: 'Done. The laugh stays in.',
      when: '09:12',
      unread: 2,
      online: true,
      about: 'You work together',
      messages: [
        ChatMessage('Hi! I’d love to work on this one.'),
        ChatMessage(
          '',
          campaign: Sample.ramadan,
          campaignRoute: '/b/campaigns/ramadan',
        ),
        ChatMessage('Great. Please send a proposal today.', mine: true),
        ChatMessage('', photo: Photos.reach, mine: true, liked: true),
        ChatMessage('Done. The laugh stays in.'),
      ],
    ),
    Chat(
      id: 'alice',
      person: Sample.alice,
      last: 'Can I film on Friday?',
      when: '08:40',
      unread: 1,
      online: true,
      about: 'You work together',
      messages: [
        ChatMessage('Hi! The lunchbox samples arrived.'),
        ChatMessage(
          '',
          campaign: lunchbox,
          campaignRoute: '/b/campaigns/lunchbox',
        ),
        ChatMessage('Great. Please film this week.', mine: true),
        ChatMessage('Can I film on Friday?'),
      ],
    ),
    Chat(
      id: 'ben',
      person: ben,
      last: 'Thank you for the review.',
      when: 'Yesterday',
      about: 'They applied',
      campaign: Sample.ramadan,
      messages: [
        ChatMessage('Your last video was lovely.', mine: true),
        ChatMessage('Thank you for the review.'),
      ],
    ),
    Chat(
      id: 'jack',
      person: jack,
      last: 'Sent you my price.',
      when: 'Tue',
      about: 'You worked together',
      campaign: Sample.ramadan,
      messages: [
        ChatMessage('Would you join Snack swap?', mine: true),
        ChatMessage('Sent you my price.'),
      ],
    ),
  ];

  static const notices = [
    Notice(
      NoticeKind.revision,
      'Jovination submitted work',
      'Ramadan breakfast stories · 14:20',
      Photos.jovination,
      'Review',
      '/b/deliverables/ramadan-jovination',
      unread: true,
      needsAction: true,
    ),
    Notice(
      NoticeKind.review,
      '3 new applications',
      'Ramadan breakfast stories · 11:02',
      Photos.krietasMark,
      'See all',
      '/b/campaigns/ramadan/applications',
      unread: true,
      face: NoticeFace.square,
    ),
    Notice(
      NoticeKind.message,
      'New message from Alice',
      'Can I film on Friday?',
      Photos.alice,
      'Reply',
      '/b/chats/alice',
      unread: true,
    ),
    Notice(
      NoticeKind.secured,
      'Your campaign is live',
      'Ramadan breakfast stories · Yesterday',
      Photos.krietasMark,
      'View',
      '/b/campaigns/ramadan',
      today: false,
      face: NoticeFace.square,
    ),
    Notice(
      NoticeKind.money,
      'Project funded',
      'TSH 450,000 held · Yesterday',
      Photos.krietasMark,
      'Receipt',
      '/b/payments',
      today: false,
      face: NoticeFace.square,
    ),
  ];

  static const home = BrandHomeData(
    creators: [Sample.alice, jack, Sample.jovination, ben],
    next: [
      NextStep(
        'Review the work',
        'From Jovination',
        '/b/deliverables/ramadan-jovination',
        photo: Photos.jovination,
        icon: NextIcon.eye,
      ),
      NextStep(
        'Fund Alice',
        'TSH 580,580 to start',
        '/b/campaigns/ramadan/fund/alice',
        photo: Photos.alice,
        icon: NextIcon.pay,
      ),
    ],
    campaigns: campaigns,
  );
}
