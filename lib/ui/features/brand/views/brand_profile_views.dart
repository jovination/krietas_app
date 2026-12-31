import 'dart:async';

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
import '../../../../domain/use_cases/find_creators.dart';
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
          StatRow(me.record),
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
  String _logo = '',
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
          'You stay verified while we check it.',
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
              'We’re checking your documents. It usually takes a few hours.',
              icon: KIcons.clock,
            ),
            Kyc.declined => const StatusHero(
              'Verification declined',
              'One document is blurry. Please send it again.',
            ),
            Kyc.none => const StatusHero(
              'Verification not started',
              'Verify once to post and fund campaigns.',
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
              ('TIN certificate', shortFile(x.tinFile)),
              ('NIDA document', shortFile(x.nidaFile)),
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
                  sub: shortFile(f),
                  icon: KIcons.document,
                  onTap: () => showDocument(context, f),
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
        sub: 'Your TIN, NIDA and a photo of each.',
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
            card: true,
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
        sub: 'Optional. More documents build trust.',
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
                  ? '${tsh(held)} is still held for creators. Finish that work first.'
                  : 'Your account and messages will be deleted.',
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

  Future<void> _save(BuildContext context, SetupViewModel vm) async {
    final business = context.read<BrandRepository>();
    final auth = context.read<AuthRepository>();
    await context.read<ProfileRepository>().editOwner(
      Role.brand,
      (p) => p.edited(
        photo: vm.logo.isEmpty ? null : vm.logo,
        name: vm.company.trim(),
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
  }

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
          busy: vm.busy,
          onBack: () => _to(2),
          onNext: () async {
            // Saved here, where a mistake can still be put right.
            if (!await vm.work(() => _save(context, vm))) return;
            if (context.mounted) context.push('/setup/brand/ready');
          },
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
      await context.read<Session>().signIn(Role.brand);
      if (context.mounted) context.go(to);
    }

    return MomentPage(
      photo: Photos.hero,
      title: 'Your brand is ready',
      sub: 'Verify once to post campaigns.',
      action: 'Verify my business',
      onAction: () => enter('/b/verification/edit'),
      second: 'Find creators',
      onSecond: () => enter('/b/discover'),
    );
  }
}

class FindCreatorsView extends StatefulWidget {
  const FindCreatorsView({super.key});

  @override
  State<FindCreatorsView> createState() => _FindCreatorsViewState();
}

class _FindCreatorsViewState extends State<FindCreatorsView> {
  CreatorSearch _filter = everyCreator;
  String _show = 'All';
  final _saved = <String>{};

  /// The pages after the first one, and the first page they belong to.
  final _later = <CreatorPage>[];
  CreatorPage? _first;

  /// The filters and the word above the list, asked together.
  CreatorSearch _with(CreatorSearch f) => (
    followers: f.followers,
    maxFollowers: f.maxFollowers,
    er: f.er,
    maxEr: f.maxEr,
    platforms: f.platforms,
    sort: f.sort,
    verified: f.verified || _show == 'Verified',
    topic: const {'All', 'Verified'}.contains(_show) ? '' : _show,
  );

  Future<CreatorPage> _load() async {
    final asked = _with(_filter);
    final page = await context.read<BrandRepository>().creators(asked);
    // Other filters were chosen meanwhile, so this is not the answer any more.
    return !mounted || asked == _with(_filter) ? page : _load();
  }

  Future<void> _more(CreatorPage first) async {
    final after = (_later.lastOrNull ?? first).next;
    try {
      final page = await context.read<BrandRepository>().creators(
        _with(_filter),
        after,
      );
      // The list changed while this was on its way.
      if (!mounted || !identical(_first, first)) return;
      setState(() => _later.add(page));
    } on Exception {
      if (mounted) {
        toast(context, 'Couldn’t load more. Try again.', icon: KIcons.help);
      }
    }
  }

  void _filters(Loader<CreatorPage> loader) {
    var f = _filter;
    int? n = loader.value?.total;
    Timer? soon;
    final repo = context.read<BrandRepository>();
    showSheet(
      context,
      'Filters',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) {
          void change(CreatorSearch next) {
            set(() {
              f = next;
              n = null;
            });
            soon?.cancel();
            soon = Timer(const Duration(milliseconds: 300), () async {
              int? found;
              try {
                found = (await repo.creators(_with(next))).total;
              } on Exception {
                // The button works without the number.
              }
              if (sheet.mounted && f == next) set(() => n = found);
            });
          }

          CreatorSearch next({
            RangeValues? followers,
            RangeValues? er,
            Set<Platform>? platforms,
            CreatorSort? sort,
            bool? verified,
          }) => (
            followers: followers?.start ?? f.followers,
            maxFollowers: followers == null
                ? f.maxFollowers
                : _cap(CreatorMetric.followers, followers.end),
            er: er?.start ?? f.er,
            maxEr: er == null
                ? f.maxEr
                : _cap(CreatorMetric.engagement, er.end),
            platforms: platforms ?? f.platforms,
            sort: sort ?? f.sort,
            verified: verified ?? f.verified,
            topic: '',
          );
          return VStack(18, [
            KText('Platform', b(14)),
            ChipWrap(
              [for (final p in Platform.values) p.label],
              (label) => f.platforms.any((p) => p.label == label),
              (label) {
                final p = Platform.values.firstWhere((p) => p.label == label);
                final choices = {...f.platforms};
                if (!choices.remove(p)) choices.add(p);
                change(next(platforms: choices));
              },
            ),
            CreatorFilterSlider(
              CreatorMetric.followers,
              RangeValues(
                f.followers,
                f.maxFollowers ?? CreatorMetric.followers.openEnd,
              ),
              (v) => change(next(followers: v)),
            ),
            CreatorFilterSlider(
              CreatorMetric.engagement,
              RangeValues(f.er, f.maxEr ?? CreatorMetric.engagement.openEnd),
              (v) => change(next(er: v)),
            ),
            KText('Sort by', b(14)),
            ChipWrap(
              [for (final s in CreatorSort.values) _sorts[s]!],
              (x) => x == _sorts[f.sort],
              (x) => change(
                next(
                  sort: CreatorSort.values.firstWhere((s) => _sorts[s] == x),
                ),
              ),
            ),
            RowsCard([
              LinkRow(
                'Verified creators only',
                sub: 'Identity and badge confirmed',
                icon: KIcons.shieldTick,
                trailing: KSwitch(
                  f.verified,
                  (v) => change(next(verified: v)),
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
                    _find(loader, filter: everyCreator);
                  }, kind: BtnKind.outline),
                ),
                Expanded(
                  child: Btn(
                    switch (n) {
                      null => 'Show creators',
                      1 => 'Show 1 creator',
                      final n => 'Show $n creators',
                    },
                    () {
                      Navigator.pop(sheet);
                      _find(loader, filter: f);
                    },
                    enabled: n != 0,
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

  static const _sorts = {
    CreatorSort.trusted: 'Default',
    CreatorSort.followers: 'Followers',
    CreatorSort.engagement: 'ER',
  };

  static double? _cap(CreatorMetric metric, double end) =>
      end == metric.openEnd ? null : end;

  void _find(
    Loader<CreatorPage> loader, {
    CreatorSearch? filter,
    String? show,
  }) {
    setState(() {
      _filter = filter ?? _filter;
      _show = show ?? _show;
    });
    loader.load();
  }

  @override
  Widget build(BuildContext context) => TabPage(
    role: Role.brand,
    index: 1,
    child: LoadPage(
      keep: true,
      load: _load,
      placeholder: (
        people: SampleBrand.creators,
        total: SampleBrand.creators.length,
        next: null,
      ),
      builder: (context, first, loader) {
        if (!identical(_first, first)) {
          _first = first;
          _later.clear();
        }
        final list = [
          ...first.people,
          for (final page in _later) ...page.people,
        ];
        final more = (_later.lastOrNull ?? first).next != null;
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
              onButton: () => _filters(loader),
            ),
            ChipRow(
              items: const ['All', 'Verified', 'Food', 'Tech', 'Beauty'],
              value: _show,
              label: (s) => s,
              onChanged: (s) => _find(loader, show: s),
            ),
            if (list.isEmpty)
              EmptyState(
                photos: const [
                  Photos.goldenHour,
                  Photos.fourPhones,
                  Photos.funkyPhone,
                ],
                title: 'No matches',
                sub: 'Widen your filters a little.',
                action: 'Clear filters',
                onAction: () =>
                    _find(loader, filter: everyCreator, show: 'All'),
              )
            else
              CoverGrid(
                key: ValueKey((_show, _filter)),
                list.length,
                (i, height) => _tile(list[i], height),
                onMore: more ? () => _more(first) : null,
              ),
          ],
        );
      },
    ),
  );

  Widget _tile(Person p, double height) {
    final saved = _saved.contains(p.id);
    return CreatorTile(
      photo: p.cover ?? p.photo,
      name: p.name,
      sub: dots([
        p.stats.firstOrNull?.$1,
        p.city.replaceFirst(' es Salaam', ''),
      ]),
      er: p.er,
      verified: p.verified,
      height: height,
      onTap: () => context.push('/people/${p.id}'),
      button: RoundBtn(
        saved ? KIcons.check : KIcons.bookmark,
        () {
          setState(() => saved ? _saved.remove(p.id) : _saved.add(p.id));
          toast(context, saved ? 'Removed from saved' : 'Creator saved');
        },
        label: saved ? 'Remove ${p.name}' : 'Save ${p.name}',
        onPhoto: true,
        iconSize: 20,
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
        KIcons.edit2,
        'Continue a draft',
        c.campaign.title,
        '/b/post?from=${c.id}',
      ),
      null => const CreateTile(
        KIcons.folder,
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
              KIcons.briefcase,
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
                KIcons.edit2,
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
        KIcons.camera,
        'Create and earn',
        'Pay for views',
        '/b/earn/new',
        wide: true,
        onTap: () async {
          if (await readyToPost(context) && context.mounted) {
            context.pushReplacement('/b/earn/new');
          }
        },
      ),
      const CreateTile(
        KIcons.users,
        'Find a creator',
        'By platform or followers',
        '/b/discover',
        wide: true,
      ),
    ]),
  );
}
