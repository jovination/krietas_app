import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../app/session.dart';
import '../../../../data/services/sample_brand.dart';
import '../../../../data/services/sample_data.dart';
import '../../../../domain/models/brand.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../core/kit.dart';
import '../../account/views/settings_views.dart';
import '../../account/views/verification_views.dart';
import '../../campaigns/views/campaign_views.dart';
import '../../discover/views/discover_views.dart';
import '../../profile/views/profile_views.dart';
import '../../setup/view_models/setup_view_model.dart';
import '../../setup/views/pickers.dart';
import 'creator_filter_slider.dart';
import 'manage_views.dart';
import 'post_views.dart';

const industries = [
  'Food & Beverage',
  'Beauty',
  'Electronics',
  'Fashion',
  'Travel',
  'Finance',
];

Future<String?> pickIndustry(BuildContext context, String current) =>
    pickOne(context, 'Industry', industries, (s) => s, current);

class _Industry extends StatelessWidget {
  const _Industry(this.value, this.onChanged);

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => Field(
    'Industry',
    icon: KIcons.tag,
    value: value,
    hint: 'Choose one',
    onTap: () async {
      final p = await pickIndustry(context, value);
      if (p != null) onChanged(p);
    },
  );
}

typedef _Mine = ({
  Person me,
  List<BrandCampaign> campaigns,
  List<Work> work,
  Business business,
});

class BrandProfileView extends StatefulWidget {
  const BrandProfileView({super.key});

  @override
  State<BrandProfileView> createState() => _BrandProfileViewState();
}

class _BrandProfileViewState extends State<BrandProfileView> {
  int _tab = 0;

  Future<_Mine> Function() _load(ProfileRepository p, BrandRepository b0) =>
      () async => (
        me: await p.me(Role.brand),
        campaigns: await b0.brandCampaigns(),
        work: _sample
            ? _work
            : [
                for (final d in await b0.deliveries())
                  if (d.status == JobStatus.approved)
                    Work(
                      d.cover ?? d.photo,
                      '',
                      title: d.campaign.title,
                      files: d.files,
                      link: d.link,
                    ),
              ],
        business: await b0.business(),
      );

  late final bool _sample = isSample(context);

  static const _work = [
    Work(Photos.reach, '3.1K'),
    Work(Photos.tote, '1.4K'),
    Work(Photos.neema, '2.0K'),
    Work(Photos.coffee, '980'),
  ];

  String _link(Person me) =>
      isSample(context) ? 'krietas.com/azaniafoods' : personLink(context, me);

  void _share(Person me) =>
      shareSheet(context, link: _link(me), sub: me.name, photo: me.photo);

  static List<(KIcons, String, String, String)> _places(_Mine v) {
    String at(String s) => s.trim().replaceFirst('@', '');
    final site = v.me.website ?? '';
    final Business(:instagram, :tiktok) = v.business;
    return [
      if (site.isNotEmpty) (KIcons.globe, 'Website', site, site),
      if (instagram.isNotEmpty)
        (
          KIcons.instagram,
          'Instagram',
          '@${at(instagram)}',
          'instagram.com/${at(instagram)}',
        ),
      if (tiktok.isNotEmpty)
        (
          KIcons.tiktok,
          'TikTok',
          '@${at(tiktok)}',
          'tiktok.com/@${at(tiktok)}',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 2,
    child: LoadPage<_Mine>(
      keep: true,
      load: _load(context.read(), context.read()),
      placeholder: (
        me: Sample.azania,
        campaigns: SampleBrand.campaigns,
        work: _work,
        business: SampleBrand.business,
      ),
      builder: (context, v, loader) {
        final me = v.me;
        return CoverPage(onRefresh: loader.load, [
          ProfileCover(
            me,
            photo: me.cover ?? me.photo,
            buttons: [
              Btn('Edit profile', () => context.push('/b/profile/edit')),
              Btn('Share', () => _share(me), kind: BtnKind.glass),
            ],
            onMore: () => showActions(context, '', [
              (KIcons.send, 'Share profile', null, () => _share(me)),
              (
                KIcons.link,
                'Copy link',
                _link(me),
                () => copyText(context, 'https://${_link(me)}', 'Link copied'),
              ),
              (
                KIcons.gear,
                'Settings',
                null,
                () => context.push('/b/settings'),
              ),
            ]),
          ),
          StatRow(me.stats),
          GlassTabs(
            const ['Campaigns', 'Work', 'About'],
            _tab,
            (i) => setState(() => _tab = i),
          ),
          Arrive(
            _tab,
            VStack(14, switch (_tab) {
              0 => [
                for (final c in v.campaigns)
                  if (c.stage == CampaignStage.open ||
                      c.stage == CampaignStage.progress)
                    CampaignCard(
                      c.campaign,
                      onTap: () => context.push('/b/campaigns/${c.id}'),
                      onMore: () => campaignActions(context, c),
                    ),
              ],
              1 => [
                if (v.work.isEmpty)
                  KText(
                    'Work you approve shows here.',
                    r(14),
                    color: context.k.muted,
                  ),
                WorkGrid(
                  v.work,
                  (w) => context.push('/b/work-full', extra: WorkSelection(w)),
                ),
              ],
              _ => [
                KCard(title: 'About', [
                  KText(me.bio, r(14)),
                  const HairLine(),
                  Fact('Industry', me.handle),
                  Fact(
                    'Location',
                    isSample(context) ? 'Dar es Salaam' : me.city,
                  ),
                ]),
                if (_places(v) case final places when places.isNotEmpty)
                  RowsCard([
                    for (final (icon, label, name, link) in places)
                      LinkRow(
                        name,
                        sub: label,
                        icon: icon,
                        onTap: () => openPublicWebsite(context, link),
                      ),
                  ]),
              ],
            }),
          ),
        ]);
      },
    ),
  );
}

class EditBrandView extends StatefulWidget {
  const EditBrandView({super.key});

  @override
  State<EditBrandView> createState() => _EditBrandViewState();
}

class _EditBrandViewState extends State<EditBrandView> {
  int _step = 1;
  String _logo = Photos.krietasMark,
      _name = '',
      _industry = '',
      _place = '',
      _bio = '',
      _website = '',
      _instagram = '';
  Business? _business;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final owner = context.read<ProfileRepository>().ownerProfile(Role.brand);
    _logo = owner.photo;
    _name = owner.name;
    _place = owner.city;
    _industry = owner.handle;
    _bio = owner.bio;
    _website = owner.website ?? '';
    _load();
  }

  Future<void> _load() async {
    try {
      final x = await context.read<BrandRepository>().business();
      if (!mounted) return;
      setState(() {
        _business = x;
        _instagram = x.instagram;
      });
    } on Exception {
      // The name, logo and place can still be changed.
    }
  }

  Future<void> _save() async {
    final profile = context.read<ProfileRepository>();
    final brand = context.read<BrandRepository>();
    final sample = isSample(context);
    setState(() => _busy = true);
    final done = await worked(() async {
      await profile.editOwner(
        Role.brand,
        (p) => p.edited(
          photo: _logo,
          name: _name,
          city: _place,
          bio: _bio,
          website: _website.trim(),
          handle: _industry,
        ),
      );
      final x = _business;
      if (sample || x == null || _instagram == x.instagram) return;
      await brand.saveBusiness(
        Business(
          industry: _industry,
          instagram: _instagram,
          tiktok: x.tiktok,
          kyc: Kyc.none,
        ),
      );
    }());
    if (!mounted) return;
    setState(() => _busy = false);
    if (!done) return;
    toast(context, 'Profile saved');
    goBack(context, '/b/profile');
  }

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) => StepBack(
    step: _step,
    onStep: _to,
    child: switch (_step) {
      1 => StepPage(
        key: const ValueKey(1),
        step: 1,
        of: 3,
        title: 'Your brand',
        sub: 'Creators see this on every campaign.',
        next: 'Continue',
        enabled: _name.trim().length > 1,
        onNext: () => _to(2),
        children: [
          Center(
            child: Column(
              spacing: 12,
              children: [
                Photo(_logo, width: 132, height: 132, radius: 44),
                SmallBtn('Change logo', () async {
                  final p = await choosePhoto(context);
                  if (mounted && p != null) setState(() => _logo = p);
                }, kind: BtnKind.light),
              ],
            ),
          ),
          Field(
            'Company name',
            icon: KIcons.briefcase,
            value: _name,
            onChanged: (v) => setState(() => _name = v),
          ),
          if (isSample(context))
            const Field(
              'Tagline',
              icon: KIcons.edit2,
              value: 'Breakfast, the Tanzanian way',
            ),
        ],
      ),
      2 => StepPage(
        key: const ValueKey(2),
        step: 2,
        of: 3,
        title: 'What you do',
        sub: 'It helps the right creators find you.',
        next: 'Continue',
        onBack: () => _to(1),
        onNext: () => _to(3),
        children: [
          _Industry(_industry, (v) => setState(() => _industry = v)),
          Field(
            'Location',
            icon: KIcons.location,
            value: _place,
            onTap: () async {
              final p = await pickLocation(context, _place);
              if (mounted && p != null) setState(() => _place = p);
            },
          ),
          Field(
            'About your brand',
            lines: 4,
            value: _bio,
            onChanged: (v) => _bio = v,
          ),
        ],
      ),
      _ => StepPage(
        key: const ValueKey(3),
        step: 3,
        of: 3,
        title: 'Where to find you',
        sub: 'Creators open these before they apply.',
        next: 'Save profile',
        onBack: () => _to(2),
        busy: _busy,
        onNext: _save,
        children: [
          Field(
            'Website',
            icon: KIcons.globe,
            value: _website,
            hint: 'yourbrand.co.tz',
            onChanged: (v) => _website = v,
          ),
          Field(
            'Instagram',
            key: ValueKey(_business == null),
            icon: KIcons.instagram,
            value: _instagram,
            hint: '@yourbrand',
            onChanged: (v) => _instagram = v,
          ),
          const Note(
            'Both links show on your public profile.',
            icon: KIcons.globe,
          ),
        ],
      ),
    },
  );
}

void updateBusinessName(BuildContext context, String name) =>
    showSheet(context, 'Update legal name', (sheet) {
      var next = name;
      return VStack(18, [
        Field(
          'Legal business name',
          icon: KIcons.profile,
          value: name,
          onChanged: (v) => next = v,
        ),
        KText(
          'Our team checks the new name against your business registration. You stay verified while they review it.',
          r(14),
          color: sheet.k.muted,
        ),
        Btn('Send for review', () {
          if (next.trim().length < 3) return;
          Navigator.pop(sheet);
          sendLegalName(context, next.trim());
        }),
      ]);
    });

class BusinessView extends StatelessWidget {
  const BusinessView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<BrandRepository>().business,
    placeholder: SampleBrand.business,
    builder: (context, x, loader) {
      void edit() => context.push('/b/verification/edit');
      final info = [x.name, x.address, x.industry, x.type, x.email, x.phone];
      final docs = [
        if (x.tinFile != null) ('TIN certificate', x.tinFile!),
        if (x.nidaFile != null) ('NIDA document', x.nidaFile!),
        if (x.brelaFile != null) ('BRELA certificate', x.brelaFile!),
      ];
      return KPage(
        title: 'Verification',
        onBack: () => goBack(context, '/b'),
        onRefresh: loader.load,
        footer: switch (x.kyc) {
          Kyc.approved => [
            Btn('Post a campaign', () => startCampaign(context)),
            Btn(
              x.badge ? 'See my badge' : 'Get the verified badge',
              () => context.push(x.badge ? '/b/badge/active' : '/b/badge'),
              kind: BtnKind.light,
            ),
          ],
          Kyc.review => [
            Btn('Find creators', () => context.push('/b/discover')),
            Btn('Update details', edit, kind: BtnKind.light),
          ],
          Kyc.declined => [Btn('Update details', edit)],
          Kyc.none => [Btn('Verify my business', edit)],
        },
        children: [
          switch (x.kyc) {
            Kyc.approved => const StatusHero(
              'Business verified',
              'You can post campaigns and add project funds.',
              icon: KIcons.shieldTick,
              big: true,
            ),
            Kyc.review => const StatusHero(
              'Under review',
              'Our team is checking your business documents, usually within a few hours. You can update details if something changed.',
              icon: KIcons.clock,
            ),
            Kyc.declined => const StatusHero(
              'Verification declined',
              'One of your documents is blurry. Take it again in good light and send it again.',
            ),
            Kyc.none => const StatusHero(
              'Verification not started',
              'Verify the business once to post campaigns and add project funds.',
            ),
          },
          CheckCard('Business information', info.every((s) => s.isNotEmpty), [
            ('Business name', x.name),
            ('Address', x.address),
            ('Industry', x.industry),
            ('Business type', x.type),
            ('Email', x.email),
            ('Phone number', x.phone),
          ]),
          CheckCard(
            'Tax and identity',
            x.tin.isNotEmpty &&
                x.nida.isNotEmpty &&
                x.tinFile != null &&
                x.nidaFile != null &&
                x.kyc != Kyc.declined,
            [
              ('TIN number', x.tin),
              ('NIDA number', x.nida),
              ('TIN certificate', fileNameOf(x.tinFile)),
              ('NIDA document', fileNameOf(x.nidaFile)),
            ],
          ),
          if (x.kyc == Kyc.review)
            const CheckCard('Submit verification', false, [
              ('Verification status', 'Pending review'),
            ], badge: StatusBadge('Pending review', Tone.wait)),
          if (docs.isNotEmpty)
            RowsCard(title: 'Attached documents', [
              for (final (t, f) in docs)
                LinkRow(
                  t,
                  sub: fileNameOf(f),
                  icon: KIcons.document,
                  onTap: () => showDocument(context, t, f),
                ),
            ]),
          if (x.kyc == Kyc.approved || x.kyc == Kyc.review)
            RowsCard([
              LinkRow(
                'Update legal name',
                sub: x.kyc == Kyc.approved
                    ? 'You stay verified while we check it'
                    : 'Use the name on your registration',
                icon: KIcons.edit2,
                onTap: () => updateBusinessName(context, x.name),
              ),
            ]),
        ],
      );
    },
  );
}

class VerifyBusinessView extends StatelessWidget {
  const VerifyBusinessView({super.key});

  @override
  Widget build(BuildContext context) => LoadPage(
    load: context.read<BrandRepository>().business,
    placeholder: SampleBrand.business,
    builder: (context, x, _) =>
        _BusinessSteps(x, key: ValueKey(Skeleton.of(context))),
  );
}

class _BusinessSteps extends StatefulWidget {
  const _BusinessSteps(this.business, {super.key});

  final Business business;

  @override
  State<_BusinessSteps> createState() => _BusinessStepsState();
}

class _BusinessStepsState extends State<_BusinessSteps> {
  int _step = 1;
  late Business _x = widget.business;
  bool _agreed = false, _busy = false;

  void _to(int s) => setState(() => _step = s);
  void _set(Business x) => setState(() => _x = x);

  @override
  Widget build(BuildContext context) => StepBack(
    step: _step,
    onStep: _to,
    child: switch (_step) {
      1 => StepPage(
        key: const ValueKey(1),
        step: 1,
        of: 4,
        title: 'Business information',
        sub: 'Your business type, name, address and industry.',
        next: 'Continue',
        enabled:
            _x.name.trim().length > 2 &&
            _x.address.trim().length > 2 &&
            _x.industry.isNotEmpty,
        action: RoundBtn(
          KIcons.checklist,
          () => context.pushReplacement('/b/verification'),
          label: 'What is needed',
          glass: true,
        ),
        onNext: () => _to(2),
        children: [
          TileRow(columns: 2, [
            for (final (i, n) in const [
              (KIcons.briefcase, 'Registered company'),
              (KIcons.profile, 'Sole proprietorship'),
              (KIcons.users, 'Partnership'),
              (KIcons.heart, 'NGO / Non-profit'),
            ])
              IconTile(i, n, _x.type == n, () => _set(_x.copyWith(type: n))),
          ]),
          Field(
            'Business or company name',
            icon: KIcons.briefcase,
            value: _x.name,
            hint: 'Azania Foods Limited',
            onChanged: (v) => _set(_x.copyWith(name: v)),
          ),
          Field(
            'Business address',
            icon: KIcons.homeSmile2,
            value: _x.address,
            hint: 'Mikocheni, Dar es Salaam',
            onChanged: (v) => _set(_x.copyWith(address: v)),
          ),
          _Industry(_x.industry, (v) => _set(_x.copyWith(industry: v))),
        ],
      ),
      2 => StepPage(
        key: const ValueKey(2),
        step: 2,
        of: 4,
        title: 'Contact information',
        sub: 'We use these for your review and your account.',
        next: 'Continue',
        enabled:
            _x.email.contains('@') &&
            _x.phone.replaceAll(RegExp(r'\D'), '').length >= 9,
        onBack: () => _to(1),
        onNext: () => _to(3),
        children: [
          Field(
            'Email',
            icon: KIcons.send,
            value: _x.email,
            hint: 'hello@yourbrand.co.tz',
            keyboard: TextInputType.emailAddress,
            onChanged: (v) => _set(_x.copyWith(email: v.trim())),
          ),
          Field(
            'Phone number',
            icon: KIcons.mobile,
            value: _x.phone,
            hint: '+255 612 345 678',
            keyboard: TextInputType.phone,
            onChanged: (v) => _set(_x.copyWith(phone: v.trim())),
          ),
        ],
      ),
      3 => StepPage(
        key: const ValueKey(3),
        step: 3,
        of: 4,
        title: 'Tax and identity',
        sub: 'Your TIN and NIDA numbers, with a document to prove each one.',
        next: 'Continue',
        enabled:
            _x.tin.length == 11 &&
            _x.nida.length == 23 &&
            _x.tinFile != null &&
            _x.nidaFile != null,
        onBack: () => _to(2),
        onNext: () => _to(4),
        children: [
          Field(
            'TIN number',
            icon: KIcons.documentText,
            value: _x.tin,
            hint: '123-456-789',
            keyboard: TextInputType.number,
            formatters: [TinFormatter()],
            onChanged: (v) => _set(_x.copyWith(tin: v)),
          ),
          DocumentField(
            label: 'TIN certificate',
            file: _x.tinFile,

            onChanged: (f) => _set(_x.copyWith(tinFile: () => f)),
          ),
          Field(
            'NIDA number (owner or representative)',
            icon: KIcons.shieldTick,
            value: _x.nida,
            hint: '19851213-12345-00001-12',
            keyboard: TextInputType.number,
            formatters: [NidaFormatter()],
            onChanged: (v) => _set(_x.copyWith(nida: v)),
          ),
          DocumentField(
            label: 'NIDA document',
            file: _x.nidaFile,

            onChanged: (f) => _set(_x.copyWith(nidaFile: () => f)),
          ),
        ],
      ),
      _ => StepPage(
        key: const ValueKey(4),
        step: 4,
        of: 4,
        title: 'Add more to build trust',
        sub: 'Optional. Brands with more documents are easier for creators to trust.',
        next: 'Submit',
        enabled: _agreed,
        busy: _busy,
        onBack: () => _to(3),
        aboveButton: Consent(
          'I agree to Krietas using my ID details to verify my account.',
          _agreed,
          (v) => setState(() => _agreed = v),
        ),
        onNext: () async {
          setState(() => _busy = true);
          final done = await worked(
            context.read<BrandRepository>().saveBusiness(
              _x.copyWith(kyc: Kyc.review),
            ),
          );
          if (!mounted) return;
          setState(() => _busy = false);
          if (!done || !context.mounted) return;
          toast(context, 'Sent for review');
          context.go('/b/verification');
        },
        children: [
          Field(
            'BRELA registration number (optional)',
            icon: KIcons.documentText,
            value: _x.brela,
            hint: 'e.g. 123456',
            keyboard: TextInputType.number,
            onChanged: (v) => _set(_x.copyWith(brela: v)),
          ),
          DocumentField(
            label: 'BRELA certificate (optional)',
            file: _x.brelaFile,

            onChanged: (f) => _set(_x.copyWith(brelaFile: () => f)),
          ),
        ],
      ),
    },
  );
}

/// 123456789 is written as 123-456-789.
class TinFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    final d = now.text.replaceAll(RegExp(r'\D'), '');
    final out = StringBuffer();
    for (var i = 0; i < d.length && i < 9; i++) {
      if (i == 3 || i == 6) out.write('-');
      out.write(d[i]);
    }
    return TextEditingValue(
      text: '$out',
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

typedef _Setup = ({Account account, Business business, BrandWallet wallet});

class BrandSettingsView extends StatelessWidget {
  const BrandSettingsView({super.key});

  Future<_Setup> Function() _load(AccountRepository a, BrandRepository b0) =>
      () async => (
        account: await a.account(),
        business: await b0.business(),
        wallet: await b0.brandWallet(),
      );

  @override
  Widget build(BuildContext context) => LoadPage<_Setup>(
    load: _load(context.read(), context.read()),
    placeholder: (
      account: Sample.account,
      business: SampleBrand.business,
      wallet: SampleBrand.wallet,
    ),
    builder: (context, v, _) {
      final me = context.read<ProfileRepository>().ownerProfile(Role.brand);
      return KPage(
        title: 'Settings',
        children: [
          RowsCard([
            LinkRow(
              me.name,
              sub: me.handle,
              photo: me.photo,
              size: 56,
              onTap: () => context.go('/b/profile'),
            ),
          ]),
          SettingsGroup('Your profile', [
            LinkRow(
              'Brand profile',
              icon: KIcons.edit2,
              onTap: () => context.push('/b/profile/edit'),
            ),
            LinkRow(
              'Verification',
              sub: switch (v.business.kyc) {
                Kyc.approved => 'Business approved',
                Kyc.review => 'Under review',
                Kyc.declined => 'Needs a new document',
                Kyc.none => 'Not started',
              },
              icon: KIcons.shieldTick,
              onTap: () => context.push('/b/verification'),
            ),
            LinkRow(
              'Billing',
              sub: dots([v.wallet.network, v.wallet.phone]),
              icon: KIcons.card,
              onTap: () => context.push('/b/billing'),
            ),
          ]),
          ...commonSettings(context, v.account, '/b'),
          Btn('Delete account', () async {
            final held = v.wallet.heldTotal;
            final yes = await confirm(
              context,
              title: 'Delete account',
              sub: held > 0
                  ? 'Your profile, campaigns and messages will be deleted. ${tsh(held)} is still held for creators, so finish that work first.'
                  : 'Your profile, campaigns and messages will be deleted.',
              action: 'Continue to delete',
              quiet: true,
            );
            if (yes && context.mounted) context.push('/b/settings/delete');
          }, kind: BtnKind.danger),
        ],
      );
    },
  );
}

/// Three steps that set up a new brand.
class SetupBrandView extends StatefulWidget {
  const SetupBrandView({super.key});

  @override
  State<SetupBrandView> createState() => _SetupBrandViewState();
}

class _SetupBrandViewState extends State<SetupBrandView> {
  int _step = 1;

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SetupViewModel>();
    final place = vm.location.split(',').first;
    return StepBack(
      step: _step,
      onStep: _to,
      child: switch (_step) {
        1 => StepPage(
          key: const ValueKey(1),
          step: 1,
          of: 3,
          title: 'Your company',
          sub: 'Creators see this name and industry on your campaigns.',
          next: 'Continue',
          enabled: vm.company.trim().length > 1,
          onNext: () => _to(2),
          children: [
            Row(
              spacing: 16,
              children: [
                Photo(vm.logo, width: 84, height: 84, radius: 28),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 8,
                  children: [
                    KText('Company logo', b(16)),
                    SmallBtn('Change logo', () async {
                      final p = await choosePhoto(context);
                      if (context.mounted && p != null) {
                        vm.change((v) => v.logo = p);
                      }
                    }, kind: BtnKind.light),
                  ],
                ),
              ],
            ),
            Field(
              'Company name',
              icon: KIcons.briefcase,
              value: vm.company,
              hint: 'Azania Foods',
              onChanged: (t) => vm.change((v) => v.company = t),
            ),
            _Industry(vm.industry, (t) => vm.change((v) => v.industry = t)),
            Field(
              'Location',
              icon: KIcons.location,
              value: vm.location,
              onTap: () async {
                final p = await pickLocation(context, vm.location);
                if (context.mounted && p != null) {
                  vm.change((v) => v.location = p);
                }
              },
            ),
          ],
        ),
        2 => StepPage(
          key: const ValueKey(2),
          step: 2,
          of: 3,
          title: 'Online presence',
          sub: 'Add your website or at least one social profile.',
          next: 'Continue',
          enabled: vm.links.any((x) => x.trim().length > 2),
          skip: vm.links.any((x) => x.trim().length > 2)
              ? null
              : 'Skip for now',
          onSkip: () => _to(3),
          onBack: () => _to(1),
          onNext: () => _to(3),
          children: [
            for (final (i, (n, icon, hint)) in const [
              ('Website', KIcons.globe, 'yourbrand.co.tz'),
              ('Instagram', KIcons.instagram, '@yourbrand'),
              ('TikTok', KIcons.tiktok, '@yourbrand'),
            ].indexed)
              Field(
                n,
                icon: icon,
                value: vm.links[i],
                hint: hint,
                onChanged: (t) => vm.change((v) => v.links[i] = t),
              ),
          ],
        ),
        _ => StepPage(
          key: const ValueKey(3),
          step: 3,
          of: 3,
          title: 'Your brand profile',
          sub: 'This is what creators read before they apply.',
          next: 'Finish setup',
          onBack: () => _to(2),
          onNext: () => context.push('/setup/brand/ready'),
          children: [
            Field(
              'Brand description',
              lines: 5,
              value: vm.bio,
              hint: 'We make breakfast flour and snacks for families across Tanzania.',
              onChanged: (t) => vm.change((v) => v.bio = t),
            ),
            RowsCard([
              Row(
                spacing: 14,
                children: [
                  Photo.round(vm.logo, 46),
                  Expanded(
                    child: TitleSub(vm.company, dots([vm.industry, place])),
                  ),
                ],
              ),
            ]),
            KText(
              'How creators will see you',
              r(14),
              color: context.k.muted,
              align: TextAlign.center,
            ),
          ],
        ),
      },
    );
  }
}

class BrandReadyView extends StatelessWidget {
  const BrandReadyView({super.key});

  @override
  Widget build(BuildContext context) {
    Future<void> enter(String to) async {
      final vm = context.read<SetupViewModel>();
      if (vm.busy) return;
      vm.busy = true;
      final done = await worked(_save(context, vm));
      vm.busy = false;
      if (done && context.mounted) context.go(to);
    }

    return MomentPage(
      photo: Photos.hero,
      title: 'Your brand is ready',
      sub: 'Verify the business once to post campaigns. You can look for creators in the meantime.',
      action: 'Verify my business',
      onAction: () => enter('/b/verification/edit'),
      second: 'Find creators',
      onSecond: () => enter('/b/discover'),
    );
  }

  Future<void> _save(BuildContext context, SetupViewModel vm) async {
    final session = context.read<Session>();
    final business = context.read<BrandRepository>();
    final auth = context.read<AuthRepository>();
    await context.read<ProfileRepository>().editOwner(
      Role.brand,
      (p) => p.edited(
        photo: vm.logo,
        name: vm.company,
        city: vm.location,
        bio: vm.bio.isEmpty ? null : vm.bio,
        website: vm.links.first.isEmpty ? null : vm.links.first,
      ),
    );
    await business.saveBusiness(
      Business(
        name: vm.company,
        industry: vm.industry,
        instagram: vm.links[1],
        tiktok: vm.links[2],
        kyc: Kyc.none,
      ),
    );
    await auth.finishSetup();
    await session.signIn(Role.brand);
  }
}

/// "56K" becomes 56000 and "7.4%" becomes 7.4.
double readNumber(String s) {
  final n = double.tryParse(s.replaceAll(RegExp('[^0-9.]'), '')) ?? 0;
  return s.contains('M')
      ? n * 1000000
      : s.contains('K')
      ? n * 1000
      : n;
}

typedef CreatorFilter = ({
  double followers,
  double maxFollowers,
  double er,
  double maxEr,
  Set<Platform> platforms,
  String sort,
  bool verified,
});

class FindCreatorsView extends StatefulWidget {
  const FindCreatorsView({super.key});

  @override
  State<FindCreatorsView> createState() => _FindCreatorsViewState();
}

class _FindCreatorsViewState extends State<FindCreatorsView> {
  static final CreatorFilter _none = (
    followers: 0,
    maxFollowers: CreatorMetric.followers.openEnd,
    er: 0,
    maxEr: CreatorMetric.engagement.openEnd,
    sort: 'Default',
    platforms: const {},
    verified: false,
  );
  CreatorFilter _filter = _none;
  String _show = 'All';
  final _saved = <String>{};

  List<Person> _pick(List<Person> all, CreatorFilter f) {
    double followers(Person p) => readNumber(p.stats.firstOrNull?.$1 ?? '0');
    double er(Person p) => readNumber(p.er ?? '0');
    final list = all
        .where(
          (p) =>
              p.stats.isNotEmpty &&
              followers(p) >= f.followers * 1000 &&
              (f.maxFollowers == CreatorMetric.followers.openEnd ||
                  followers(p) <= f.maxFollowers * 1000) &&
              er(p) >= f.er &&
              (f.maxEr == CreatorMetric.engagement.openEnd ||
                  er(p) <= f.maxEr) &&
              (f.platforms.isEmpty ||
                  context
                      .read<BrandRepository>()
                      .creatorPlatforms(p.id)
                      .any(f.platforms.contains)) &&
              (!f.verified || p.verified) &&
              switch (_show) {
                'All' => true,
                'Verified' => p.verified,
                _ => p.about.toLowerCase().contains(_show.toLowerCase()),
              },
        )
        .toList();
    if (f.sort == 'Followers') {
      list.sort((a, z) => followers(z).compareTo(followers(a)));
    } else if (f.sort == 'ER') {
      list.sort((a, z) => er(z).compareTo(er(a)));
    }
    return list;
  }

  void _filters(List<Person> all) {
    var f = _filter;
    showSheet(
      context,
      'Filters',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) {
          CreatorFilter next({
            double? from,
            double? to,
            double? er,
            double? maxEr,
            Set<Platform>? platforms,
            String? sort,
            bool? verified,
          }) => (
            followers: from ?? f.followers,
            maxFollowers: to ?? f.maxFollowers,
            er: er ?? f.er,
            maxEr: maxEr ?? f.maxEr,
            platforms: platforms ?? f.platforms,
            sort: sort ?? f.sort,
            verified: verified ?? f.verified,
          );
          final n = _pick(all, f).length;
          return VStack(18, [
            KText('Platform', b(14)),
            ChipWrap(
              [for (final p in Platform.values) p.label],
              (label) => f.platforms.any((p) => p.label == label),
              (label) {
                final p = Platform.values.firstWhere((p) => p.label == label);
                final choices = {...f.platforms};
                if (!choices.remove(p)) choices.add(p);
                set(() => f = next(platforms: choices));
              },
            ),
            CreatorFilterSlider(
              CreatorMetric.followers,
              RangeValues(f.followers, f.maxFollowers),
              (v) => set(() => f = next(from: v.start, to: v.end)),
            ),
            CreatorFilterSlider(
              CreatorMetric.engagement,
              RangeValues(f.er, f.maxEr),
              (v) => set(() => f = next(er: v.start, maxEr: v.end)),
            ),
            KText('Sort by', b(14)),
            ChipWrap(
              const ['Default', 'Followers', 'ER'],
              (x) => x == f.sort,
              (x) => set(() => f = next(sort: x)),
            ),
            RowsCard([
              LinkRow(
                'Verified creators only',
                sub: 'Identity and badge confirmed',
                icon: KIcons.shieldTick,
                trailing: KSwitch(
                  f.verified,
                  (v) => set(() => f = next(verified: v)),
                  label: 'Verified creators only',
                ),
              ),
            ]),
            Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Btn('Clear', () {
                    Navigator.pop(sheet);
                    setState(() => _filter = _none);
                  }, kind: BtnKind.outline),
                ),
                Expanded(
                  child: Btn(
                    n == 1 ? 'Show 1 creator' : 'Show $n creators',
                    () {
                      Navigator.pop(sheet);
                      setState(() => _filter = f);
                    },
                    enabled: n > 0,
                  ),
                ),
              ],
            ),
          ]);
        },
      ),
      animateSize: false,
    );
  }

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 1,
    child: LoadPage(
      keep: true,
      load: context.read<BrandRepository>().creators,
      placeholder: SampleBrand.creators,
      builder: (context, all, loader) {
        final list = _pick(all, _filter);
        return KPage(
          glow: true,
          bottomSpace: Room.bar,
          top: const HomeBar(Role.brand),
          onRefresh: loader.load,
          children: [
            Semantics(header: true, child: KText('Find your creator', h(32))),
            SearchField(
              'Search by name or handle',
              onTap: () => context.push('/b/search'),
              button: KIcons.filter,
              buttonLabel: 'Filter creators',
              onButton: () => _filters(all),
            ),
            ChipRow(
              items: const ['All', 'Verified', 'Food', 'Tech', 'Beauty'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => setState(() => _show = s),
            ),
            if (list.isEmpty)
              EmptyState(
                photos: const [
                  Photos.goldenHour,
                  Photos.fourPhones,
                  Photos.funkyPhone,
                ],
                title: 'No matches',
                sub: 'We looked everywhere. Widen your filters a little.',
                action: 'Clear filters',
                onAction: () => setState(() {
                  _filter = _none;
                  _show = 'All';
                }),
              )
            else
              TileRow(columns: 2, [for (final p in list) _tile(p)]),
          ],
        );
      },
    ),
  );

  Widget _tile(Person p) {
    final saved = _saved.contains(p.id);
    return Tap(
      label: 'Open ${p.name}',
      onTap: () => context.push('/people/${p.id}'),
      child: Photo(
        p.cover ?? p.photo,
        height: 250,
        radius: 32,
        shade: Shades.tile,
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: p.er == null
                        ? const SizedBox.shrink()
                        : GlassBadge('${p.er} ER'),
                  ),
                ),
                RoundBtn(
                  saved ? KIcons.check : KIcons.bookmark,
                  () {
                    setState(
                      () => saved ? _saved.remove(p.id) : _saved.add(p.id),
                    );
                    toast(
                      context,
                      saved ? 'Removed from saved' : 'Creator saved',
                    );
                  },
                  label: saved ? 'Remove ${p.name}' : 'Save ${p.name}',
                  onPhoto: true,
                  bg: const Color(0x6B000000),
                  iconSize: 20,
                ),
              ],
            ),
            const Spacer(),
            Row(
              spacing: 4,
              children: [
                Flexible(
                  child: KText(p.name, b(16), color: Colors.white, max: 1),
                ),
                if (p.verified)
                  const KIcon(
                    KIcons.verifiedFill,
                    size: 18,
                    color: Brand.green,
                  ),
              ],
            ),
            KText(
              dots([
                p.stats.firstOrNull?.$1,
                p.city.replaceFirst(' es Salaam', ''),
              ]),
              r(12),
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

/// The newest draft, or a way to all campaigns when there is none.
class _DraftTile extends StatefulWidget {
  const _DraftTile();

  @override
  State<_DraftTile> createState() => _DraftTileState();
}

class _DraftTileState extends State<_DraftTile> {
  late final Future<BrandCampaign?> _draft = () async {
    try {
      return (await context.read<BrandRepository>().brandCampaigns())
          .where((c) => c.stage == CampaignStage.draft)
          .firstOrNull;
    } on Exception {
      return null;
    }
  }();

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _draft,
    builder: (context, x) => switch (x.data) {
      final c? => CreateTile(
        c.campaign.photo,
        'Continue a draft',
        c.campaign.title,
        '/b/post?from=${c.id}',
      ),
      null => const CreateTile(
        Photos.fourPhones,
        'My campaigns',
        'Open, drafts and closed',
        '/b/campaigns',
      ),
    },
  );
}

class BrandCreateSheet extends StatelessWidget {
  const BrandCreateSheet({super.key});

  @override
  Widget build(BuildContext context) => KSheet(
    title: 'Create',
    child: VStack(10, [
      Row(
        spacing: 10,
        children: [
          Expanded(
            child: CreateTile(
              Photos.redPhone,
              'Post a campaign',
              'Write a brief and hire',
              '/b/post',
              onTap: () async {
                if (await readyToPost(context) && context.mounted) {
                  context.pushReplacement('/b/post');
                }
              },
            ),
          ),
          if (isSample(context))
            const Expanded(
              child: CreateTile(
                Photos.fourPhones,
                'Continue a draft',
                'Snack swap',
                '/b/post?from=snack',
              ),
            )
          else
            const Expanded(child: _DraftTile()),
        ],
      ),
      CreateTile(
        Photos.friends,
        'Create and earn',
        'Creators post videos, you pay for views',
        '/b/earn/new',
        height: 130,
        onTap: () async {
          if (await readyToPost(context) && context.mounted) {
            context.pushReplacement('/b/earn/new');
          }
        },
      ),
      const CreateTile(
        Photos.alice,
        'Find a creator',
        'By platform or followers',
        '/b/discover',
        height: 130,
      ),
    ]),
  );
}
