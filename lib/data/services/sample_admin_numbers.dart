import '../../domain/models/admin_numbers.dart';
import '../../domain/models/admin_page.dart';
import '../../domain/models/models.dart';
import '../../ui/core/theme/photos.dart';

/// The made-up figures of the design.
abstract final class SampleNumbers {
  /// Only its shape is drawn, while the real one loads.
  static const waiting = AdminWaiting(
    checks: 5,
    checkFaces: ['', ''],
    campaigns: 2,
    earnCampaigns: 1,
    funds: 3,
    fundsAmount: 1200000,
    payouts: 4,
    payoutsAmount: 740000,
    reports: 3,
  );

  static const platform = PlatformNumbers(
    creators: 2106,
    verifiedCreators: 312,
    brands: 312,
    payingBrands: 148,
    faces: [Photos.jovination, Photos.joyce],
    openCampaigns: 36,
    joined: [
      ('Jul', 62),
      ('Aug', 88),
      ('Sep', 94),
      ('Oct', 121),
      ('Nov', 147),
      ('Dec', 186),
    ],
    payments: (done: 412, pending: 18, failed: 64),
    toCheck: 14,
    accepted: 38,
    held: 8400000,
    paidOut: 21000000,
    spent: 31000000,
    earned: [
      ('Jul', 360000),
      ('Aug', 513000),
      ('Sep', 615000),
      ('Oct', 718000),
      ('Nov', 923000),
      ('Dec', 1385000),
    ],
    heldAt: [
      ('Jul', 2050000),
      ('Aug', 3360000),
      ('Sep', 2800000),
      ('Oct', 4660000),
      ('Nov', 5780000),
      ('Dec', 8400000),
    ],
    moved: [
      ('Jul', 6700000),
      ('Aug', 11500000),
      ('Sep', 10100000),
      ('Oct', 17500000),
      ('Nov', 21600000),
      ('Dec', 31000000),
    ],
    movedIn: 19600000,
    movedOut: 11400000,
    earnings: {
      'This month': EarningsPeriod(
        1385000,
        [
          ('Wk 1', 190000),
          ('Wk 2', 259000),
          ('Wk 3', 311000),
          ('Wk 4', 280000),
          ('Wk 5', 345000),
        ],
        '1 Dec',
        {Fee.funding: 840000, Fee.platform: 285000, Fee.badge: 260000},
      ),
      '6 months': EarningsPeriod(
        5940000,
        [
          ('Jul', 480000),
          ('Aug', 580000),
          ('Sep', 760000),
          ('Oct', 830000),
          ('Nov', 1080000),
          ('Dec', 1385000),
        ],
        '1 Jul',
        {Fee.funding: 3610000, Fee.platform: 1240000, Fee.badge: 1090000},
      ),
      'All time': EarningsPeriod(
        9260000,
        [
          ('Mar', 277000),
          ('Apr', 332000),
          ('May', 415000),
          ('Jun', 499000),
          ('Jul', 609000),
          ('Aug', 720000),
          ('Sep', 831000),
          ('Oct', 970000),
          ('Nov', 1163000),
          ('Dec', 1385000),
        ],
        '1 Mar',
        {Fee.funding: 5720000, Fee.platform: 1930000, Fee.badge: 1610000},
      ),
    },
    funded: {
      '6 months': [
        ('Jul', 2700000),
        ('Aug', 3800000),
        ('Sep', 3500000),
        ('Oct', 5400000),
        ('Nov', 7200000),
        ('Dec', 8400000),
      ],
      '3 months': [('Oct', 5400000), ('Nov', 7200000), ('Dec', 8400000)],
      'This month': [
        ('Wk 1', 1500000),
        ('Wk 2', 2000000),
        ('Wk 3', 2300000),
        ('Wk 4', 2600000),
      ],
    },
    fundingFees: 3100000,
    platformFees: 1050000,
    pendingFees: 420000,
    notFunded: (3, 135000),
    noBadge: (8, 80000),
    latest: [
      FeeLine(
        Fee.funding,
        'Ramadan breakfast stories',
        'Azania Foods',
        45000,
        moveId: 't1',
      ),
      FeeLine(Fee.badge, 'Alice', 'Airtel Money', 10000, moveId: 't3'),
    ],
    verified: 1846,
    rejected: 92,
    categories: [('Food', .28), ('Beauty', .23), ('Tech', .17)],
    industries: [
      ('Food & Beverage', .31),
      ('Travel', .19),
      ('Electronics', .14),
    ],
  );

  /// Ten columns that grow, as in the design.
  static List<Bar> _grow(int last, double start) => [
    for (var i = 0; i < 10; i++)
      (
        i == 0
            ? '28 Nov'
            : i == 9
            ? '27 Dec'
            : '',
        (last * (start + (1 - start) * (i / 9) * (i.isOdd ? 1 : .94))).round(),
      ),
  ];

  static final referrals = ReferralNumbers(
    earned: 410250,
    budget: 1000000,
    visits: 2940,
    joined: 318,
    verified: 141,
    badges: 75,
    trends: [_grow(400, .55), _grow(44, .45), _grow(21, .4), _grow(12, .3)],
    places: const [
      InvitePlace('Instagram', 1235, 138, 61),
      InvitePlace('WhatsApp', 970, 112, 54),
      InvitePlace('TikTok', 470, 46, 18),
      InvitePlace('Direct', 265, 22, 8),
    ],
    top: const [
      ('jovination', 'Jovination', Photos.jovination, 11500),
      ('alice', 'Alice', Photos.alice, 10750),
    ],
    held: const [
      HeldReward(
        id: 'r1',
        amount: 5000,
        inviter: 'Jovination',
        invited: 'Zuhura',
        reached: 'Got the verified badge',
        why: 'Two accounts were made on the same phone.',
      ),
    ],
  );

  static SourceNumbers sources(int days) => SourceNumbers(
    accounts: _grow(
      days == 7
          ? 24
          : days == 30
          ? 74
          : 182,
      .5,
    ),
    channels: const [
      ('Invitations', 318),
      ('Social media', 96),
      ('Search', 62),
      ('Direct', 48),
      ('Other websites', 16),
    ],
    clicks: 2940,
    visitors: 2310,
    repeats: 410,
    bots: 186,
    links: const [
      ('Jovination', 'Instagram', 64, 8),
      ('Alice', 'WhatsApp', 58, 7),
      ('Azania Foods', 'Instagram', 26, 4),
    ],
    sites: const [
      ('instagram.com', 1180, 138),
      ('whatsapp.com', 940, 112),
      ('tiktok.com', 452, 46),
    ],
    countries: const [('Tanzania', 462), ('Kenya', 54), ('Uganda', 24)],
    devices: const [('Phone', 498), ('Computer', 42)],
  );

  static const social = SocialNumbers(
    followers: 18600000,
    accounts: 1204,
    verified: 312,
    er: 5.9,
    platforms: {
      Platform.instagram: 712,
      Platform.tiktok: 388,
      Platform.youtube: 104,
    },
  );

  static const log = [
    LogEntry(
      'Project funded',
      'Azania Foods · 14:02',
      LogKind.money,
      amount: 502425,
      route: '/a/funds/ramadan',
    ),
    LogEntry(
      'Verification approved',
      'Jack, by Krietas team · 13:40',
      LogKind.security,
      route: '/a/reviews/jack',
    ),
    LogEntry('Admin signed in', '2-step used · 08:51', LogKind.security),
    LogEntry(
      'Withdrawal requested',
      'Jovination · 09:12',
      LogKind.money,
      amount: 200000,
      route: '/a/withdrawals/jovination',
    ),
  ];

  static const budgets = [
    ServiceUse('Email', '39 of 100', 'today', .39),
    ServiceUse('Web research', '210 of 500', 'this month', .42),
    ServiceUse('AI', r'$0.41 of $2.00', 'today', .21),
    ServiceUse('Instagram data', r'$3.10 of $5.00', 'this month', .62),
  ];

  static const reports = [
    AiReport(
      id: 'dec',
      title: 'December so far',
      when: 'Today',
      summary: 'Two brands funded projects. One withdrawal waits for approval because the phone number changed.',
      points: [
        ('Good news', 'Funded projects are up from 5 to 7', false),
        ('Needs attention', 'Case Bar’s payment failed twice', true),
      ],
    ),
    AiReport(
      id: 'pay',
      title: 'Payments this week',
      when: 'Friday',
      summary: 'Two brands funded projects. One withdrawal waits for you.',
      reviewed: true,
      points: [
        ('Good news', 'Funded projects are up from 5 to 7', false),
        ('Needs attention', 'Case Bar’s payment failed twice', true),
      ],
    ),
  ];

  static const routines = [
    ('Brand outreach', 'Next run 15:00'),
    ('Payout checks', 'Every 10 minutes'),
    ('Campaign matching', 'Every hour'),
    ('Lead research', 'Every day, 08:00'),
  ];

  static const runs = [
    AgentRun('Match creators to campaigns', 'Ran 14:00 · 6 matches'),
    AgentRun('Follow up with brands', 'Ran 13:30 · 3 emails'),
    AgentRun(
      'Lead research stopped',
      'Firecrawl ran out of credits at 11:20',
      agent: 'growth',
      failed: true,
    ),
  ];

  static const growth = [
    ('Brands contacted', '42'),
    ('Replies', '9'),
    ('Joined this month', '5'),
    ('First campaigns', '3'),
  ];

  static const knowledge = [
    Learned(
      id: 'k1',
      text: 'Food brands reply fastest on Tuesdays',
      who: 'Growth',
      level: 'High',
      proof: 'Seen in 38 emails',
      source: 'Outreach results, December',
    ),
    Learned(
      id: 'k2',
      text: 'Creators with 3 or more posts get hired more',
      who: 'Matching',
      level: 'High',
      proof: 'Seen in 38 emails',
      source: 'Outreach results, December',
    ),
    Learned(
      id: 'k3',
      text: 'Payment problems mostly come from low balance',
      who: 'Support',
      level: 'Medium',
      proof: 'Seen in 38 emails',
      source: 'Outreach results, December',
    ),
  ];

  static const mailTasks = [
    MailTask('m1', 'Welcome new brands', '3 brands · today, 15:00'),
    MailTask('m2', 'Follow up with Case Bar', '1 brand · tomorrow, 09:00'),
  ];
  static const mailSent = [
    MailTask('m3', 'Help finishing your payment', 'Case Bar', sent: true),
    MailTask('m4', 'Your campaign is live', 'Azania Foods', sent: true),
  ];
  static const targets = [
    MailTarget('casebar', 'Case Bar', email: 'hello@casebar.example'),
    MailTarget('azania', 'Azania Foods', email: 'hello@azania.example'),
    MailTarget('zanzibar', 'Zanzibar Stays', email: 'hello@stays.example'),
    MailTarget('kariakoo', 'Kariakoo Mobile', email: 'hello@kariakoo.example'),
  ];
}
