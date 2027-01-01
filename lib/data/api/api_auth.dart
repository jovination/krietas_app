import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;

import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../../domain/use_cases/versions.dart';
import '../passkeys/passkeys.dart';
import '../uploads/upload.dart';
import 'api_json.dart';
import 'api_store.dart';

mixin ApiAuth on ApiStore
    implements AuthRepository, AccountRepository, PushDevices, AppVersions {
  // Signing in ----------------------------------------------------------------

  String? _pending;

  @override
  Future<void> sendCode(String email, {String? name}) => change(
    () => name == null
        ? api.post('/auth/otp/send', {'email': email})
        : api.post('/auth/signup', {'name': name, 'email': email}),
  );

  @override
  Future<SignInStep> checkCode(
    String email,
    String code, {
    String? name,
    String? invitation,
  }) => _step(
    () => api.post('/auth/otp/verify', {
      'email': email,
      'code': code,
      'name': ?name,
      'ref': ?invitation,
      // The page for new accounts says that Krietas is for 18 and older.
      if (name != null) 'age_confirmed': true,
    }),
  );

  @override
  Future<String?> inviter(String code) async {
    try {
      final found = await api.map(
        '/referrals/invite/${Uri.encodeComponent(code)}',
      );
      return found.text('inviter');
    } on ApiException {
      return null;
    } on OfflineException {
      return null;
    }
  }

  /// The passkeys of this phone. Tests use their own.
  Passkeys passkeys = const PhonePasskeys();

  /// Asks for the options at [path], lets [ask] show them to the person and
  /// sends the answer back. Null when the person changed their mind.
  Future<dynamic> _passkey(
    String path,
    Future<Map<String, Object?>?> Function(Map<String, Object?>) ask,
  ) async {
    final options = Json.from(await api.post('$path/options', {}) as Map);
    final credential = await ask(
      (options['publicKey']! as Map).cast<String, Object?>(),
    );
    return credential == null
        ? null
        : api.post('$path/verify', {
            'ceremony': options.str('ceremony'),
            'credential': credential,
          });
  }

  @override
  Future<SignInStep?> signInWithPasskey() => attempt(() async {
    final answer = await _passkey('/auth/passkeys/login', passkeys.use);
    return answer == null ? null : _signedIn(Json.from(answer as Map));
  });

  @override
  Future<bool> addPasskey() => change(
    () async =>
        await _passkey('/auth/passkeys/register', passkeys.create) != null,
  );

  @override
  Future<SignInStep> checkTwoStep(String code) => _step(
    () => api.post('/auth/2fa/verify', {
      'pending_token': _pending ?? '',
      'code': code,
    }),
  );

  Future<SignInStep> _step(Future<dynamic> Function() ask) async {
    final Json answer;
    try {
      answer = Json.from(await ask() as Map);
    } on ApiException catch (e) {
      if (const {400, 401, 422}.contains(e.status)) return const WrongCode();
      return change(() => throw e);
    } on OfflineException catch (e) {
      return change(() => throw e);
    }
    return _signedIn(answer);
  }

  Future<SignInStep> _signedIn(Json answer) async {
    if (answer.flag('requires_2fa')) {
      _pending = answer.str('pending_token');
      return const NeedsTwoStep();
    }
    _pending = null;
    forgetPerson();
    await api.tokens.save((
      access: answer.str('access_token'),
      refresh: answer.str('refresh_token'),
    ));
    return _whereTo();
  }

  Future<SignInStep> _whereTo() async {
    final me = await whoAmI();
    return me.flag('onboarding_complete')
        ? SignedIn(Role.values.byName(me.str('role')))
        : const NeedsSetup();
  }

  @override
  Future<SignInStep?> resume() async =>
      api.tokens.tokens == null ? null : _whereTo();

  @override
  Future<void> chooseRole(Role role) => change(() async {
    await api.patch('/me/onboarding', {
      'role': role.name,
      'onboarding_complete': false,
    });
    forgetMe();
  });

  @override
  Future<void> finishSetup() => change(() async {
    await api.patch('/me/onboarding', {'onboarding_complete': true});
    forgetMe();
  });

  @override
  Future<void> signOut() async {
    final refresh = api.tokens.tokens?.refresh;
    await api.tokens.save(null);
    forgetPerson();
    if (refresh == null) return;
    // Leaving works without a connection. The token runs out by itself.
    unawaited(
      api
          .post('/auth/logout', {'refresh_token': refresh})
          .then<void>((_) {}, onError: (_) {}),
    );
  }

  @override
  Future<void> savePushDevice(String token) => api.put('/me/push-devices', {
    'token': token,
    'platform': defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android',
  });

  @override
  Future<void> dropPushDevice(String token) =>
      api.post('/me/push-devices/remove', {'token': token});

  /// What the server says about the app on this kind of phone.
  Future<Json?> _thisPhone() async => (await api.map('/platform/app-version'))
      .child(defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');

  @override
  Future<bool> passkeysReady() async =>
      (await _thisPhone())?.flag('passkeys') ?? false;

  @override
  Future<String?> updateFor(String version) async {
    final mine = await _thisPhone();
    final store = mine?.text('store_url');
    // Without a store to go to, asking would only lock people out.
    return store != null && isOlder(version, mine!.str('minimum'))
        ? store
        : null;
  }

  // The account ---------------------------------------------------------------

  /// Names in the app and what the API calls them.
  static const _channels = {'In the app': 'in_app', 'Email': 'email'};
  static const _topics = {
    'Campaigns and proposals': ['applications', 'campaigns'],
    'Work and revisions': ['campaigns'],
    'Payments and withdrawals': ['payments'],
    'Messages': ['messages'],
    'Verification': ['kyc'],
    'Account': ['account'],
    'News and offers': ['marketing'],
  };

  static Kyc kycOf(String status) => switch (status) {
    'pending' => Kyc.review,
    'verified' => Kyc.approved,
    'rejected' => Kyc.declined,
    _ => Kyc.none,
  };

  final _passkeys = <String>[];

  /// Price of the badge, which comes with the identity check.
  void readBadgePrice(Json kyc, Role role) {
    final price = kyc.count('kyc_fee_amount');
    if (price == 0) return;
    final fee = kyc.count('kyc_fee_total', price) - price;
    Fees.now = role == Role.brand
        ? Fees.now.copyWith(brandBadge: price, brandBadgeFee: fee)
        : Fees.now.copyWith(creatorBadge: price, creatorBadgeFee: fee);
  }

  @override
  Future<Account> account() async {
    final me = await whoAmI();
    final admin = me.str('role') == 'admin';
    final loads = [
      admin ? Future.value(Json()) : api.map('/kyc/me'),
      api.map('/me/security'),
      api.map('/me/notification-preferences'),
    ];
    final keys = api.list('/auth/passkeys');
    final target = admin
        ? Future<dynamic>.value()
        : api.get('/me/payment-destination');
    await Future.wait([...loads, keys, target]);
    final [kyc, security, prefs] = await Future.wait(loads);
    final passkeys = await keys, saved = await target;
    readBadgePrice(kyc, me.str('role') == 'brand' ? Role.brand : Role.creator);
    final sub = kyc.child('submission') ?? kyc;
    final details = sub.child('creator_kyc') ?? Json();
    final channels = prefs.child('channels') ?? Json();
    final topics = prefs.child('categories') ?? Json();
    bool wants(String topic) {
      final t = topics.child(topic);
      return t != null && (t.flag('in_app') || t.flag('email'));
    }

    _passkeys
      ..clear()
      ..addAll([for (final p in passkeys) p.str('id')]);
    final number = saved is Map ? Json.from(saved).str('phone') : '';
    return Account(
      email: me.str('email'),
      phone: phoneText(details.str('phone', number)),
      legalName: details.str('legal_name', me.str('name')),
      nida: details.str('nida_number'),
      document: details.text('nida_document_path'),
      kyc: kycOf(kyc.str('status')),
      reviewReason: sub.str('rejection_reason'),
      badge: kyc.flag('trusted_verified'),
      twoStep: security.flag('totp_enabled'),
      passkeys: [
        for (final p in passkeys)
          (p.str('name', 'Passkey'), longDay(p.time('created_at')!)),
      ],
      alerts: {
        for (final MapEntry(:key, :value) in _channels.entries)
          if (channels.flag(value)) key,
        for (final MapEntry(:key, :value) in _topics.entries)
          if (value.any(wants)) key,
      },
    );
  }

  /// Only the notification choices are saved this way. Everything else on the
  /// account has its own step, because it needs a code.
  @override
  Future<void> saveAccount(Account account) => change(() async {
    final before = (await this.account()).alerts;
    final flipped = {
      ...before.difference(account.alerts),
      ...account.alerts.difference(before),
    };
    if (flipped.isEmpty) return;
    await api.patch('/me/notification-preferences', {
      'channels': {
        for (final MapEntry(:key, :value) in _channels.entries)
          if (flipped.contains(key)) value: account.alerts.contains(key),
      },
      'categories': {
        for (final MapEntry(:key, :value) in _topics.entries)
          if (flipped.contains(key))
            for (final topic in value)
              topic: {
                'in_app': account.alerts.contains(key),
                'email': account.alerts.contains(key),
              },
      },
    });
  });

  @override
  Future<void> submitVerification(Account account) => change(() async {
    final file = account.document ?? '';
    await api.post('/kyc/creator', {
      'legal_name': account.legalName.trim(),
      'email': (await whoAmI()).str('email'),
      'phone': phoneDigits(account.phone),
      'nida_number': account.nida,
      'nida_document_path': isLocalAttachment(file)
          ? await sendFile(file, 'kyc')
          : file,
    });
  });

  @override
  Future<void> rename(Role role, String name) => change(() async {
    await (role == Role.admin
        ? api.patch('/me/profile', {'name': name})
        : api.patch(role == Role.brand ? '/brands/me' : '/creators/me', {
            'name': name,
          }));
    forgetMe();
    forgetPeople();
  });

  @override
  Future<void> changeLegalName(String name) =>
      change(() => api.post('/kyc/legal-name', {'legal_name': name.trim()}));

  @override
  Future<void> sendEmailCode(String email) =>
      change(() => api.post('/me/email/change/request', {'new_email': email}));

  @override
  Future<void> changeEmail(String email, String code, {String twoStep = ''}) =>
      change(() async {
        await api.patch('/me/email', {
          'new_email': email,
          'code': code,
          if (twoStep.isNotEmpty) 'totp_code': twoStep,
        });
        forgetMe();
      });

  @override
  Future<String> setupKey() => change(
    () async =>
        Json.from(await api.post('/me/security/2fa/setup') as Map)
            .str('secret'),
  );

  List<String> _codes(dynamic answer) =>
      Json.from(answer as Map).strings('backup_codes');

  @override
  Future<List<String>> turnOnTwoStep(String code) => change(
    () async =>
        _codes(await api.post('/me/security/2fa/enable', {'code': code})),
  );

  @override
  Future<List<String>> newBackupCodes(String code) => change(
    () async =>
        _codes(await api.post('/me/security/2fa/backup-codes', {'code': code})),
  );

  @override
  Future<void> turnOffTwoStep(String code) =>
      change(() => api.post('/me/security/2fa/disable', {'code': code}));

  @override
  Future<void> removePasskey(int index) =>
      change(() => api.delete('/auth/passkeys/${_passkeys[index]}'));

  @override
  Future<void> sendDeleteCode() => change(() => api.post('/me/delete/request'));

  @override
  Future<void> deleteAccount(
    String email,
    String code, {
    String twoStep = '',
  }) => change(() async {
    await api.post('/me/delete', {
      'confirm_email': email,
      'code': code,
      if (twoStep.isNotEmpty) 'totp_code': twoStep,
    });
    await api.tokens.save(null);
    forgetPerson();
  });

  // Inviting ------------------------------------------------------------------

  static const _places = {
    'whatsapp': 'WhatsApp',
    'instagram': 'Instagram',
    'tiktok': 'TikTok',
    'facebook': 'Facebook',
    'telegram': 'Telegram',
    'website': 'Website',
    'x': 'X',
    'direct': 'Your link',
    'profile': 'Your profile',
  };

  String _place(String source) => _places[source] ?? 'Somewhere else';

  @override
  Future<Invites> invites(Role role) async {
    final r = await api.map('/referrals/me');
    final rewards = r.child('rewards') ?? Json();
    final earned = r.child('earned') ?? Json();
    final links = r.rows('links');
    final daily = r.rows('daily');
    String address(Json l) => '${api.site.host}/r/${l.str('code')}';
    final main = links.where((l) => l.flag('is_default')).firstOrNull;
    const keys = ['clicks', 'joined', 'verified', 'badges'];
    // Thirty days fit the page as ten groups of three.
    final groups = [
      for (final key in keys)
        [
          for (var i = 0; i < daily.length; i += 3)
            daily.skip(i).take(3).fold(0, (a, d) => a + d.count(key)),
        ],
    ];
    return Invites(
      open: r.flag('can_refer'),
      closedText: r.str('reason', 'Inviting is not open right now.'),
      link: main == null ? '' : address(main),
      totals: [for (final g in groups) g.fold(0, (a, n) => a + n)],
      days: groups,
      earned: earned.count('available') + earned.count('pending'),
      ready: earned.count('available'),
      waiting: earned.count('pending') + earned.count('waiting_for_budget'),
      holdDays: rewards.count('hold_days'),
      // A brand can bring in more than a creator, or the other way round.
      reward: max(
        rewards.count('creator_kyc') + rewards.count('creator_badge'),
        rewards.count('brand_kyc') + rewards.count('brand_badge'),
      ),
      places: [
        for (final s in r.rows('sources'))
          (
            _place(s.str('source')),
            s.count('clicks'),
            s.count('joined'),
            s.count('verified'),
          ),
      ],
      people: [
        for (final p in r.rows('people'))
          (
            p.str('first_name', 'New member'),
            switch (p.str('stage')) {
              'badge' => 'Got the verified badge',
              'verified' => 'Verified',
              _ => 'Joined, not verified yet',
            },
            p.count('earned'),
          ),
      ],
      links: [
        for (final l in links)
          if (!l.flag('is_default') && l.str('source') != 'profile')
            TrackedLink(
              _place(l.str('source')),
              l.str('placement').replaceAll('_', ' '),
              '${l.count('clicks')} visits · ${l.count('verified')} verified',
              name: l.str('campaign'),
              id: l.str('id'),
              url: address(l),
            ),
      ],
    );
  }

  @override
  Future<String> makeLink(String place, String use, String name) =>
      change(() async {
        final l = Json.from(
          await api.post('/referrals/links', {
            'source': place.toLowerCase(),
            'placement': use.toLowerCase().replaceAll(' ', '_'),
            if (name.isNotEmpty) 'campaign': name,
          }) as Map,
        );
        final code = l.str('code', l.child('link')?.str('code') ?? '');
        return '${api.site.host}/r/$code';
      });

  @override
  Future<void> removeLink(TrackedLink link) =>
      change(() => api.delete('/referrals/links/${link.id}'));

  // Help ----------------------------------------------------------------------

  /// The names the API has for what a message is about.
  static const _supportTopics = {
    'Payments and payouts': 'payments',
    'Verification': 'verification',
    'A campaign': 'support',
    'My account': 'support',
  };

  @override
  Future<void> contactSupport(String topic, String email, String message) =>
      change(() async {
        final signedIn = api.tokens.tokens != null;
        await api.post('/contact', {
          'name': signedIn ? (await whoAmI()).str('name', email) : email,
          'email': email,
          'topic': _supportTopics[topic] ?? 'other',
          'message': message,
          'page': '/app',
        });
      });

  @override
  Future<List<Blocked>> blocked() async => [
    for (final p in await api.list('/me/blocks'))
      (id: p.str('user_id'), name: p.str('name')),
  ];

  @override
  Future<void> block(String id, String name) =>
      change(() => api.put('/me/blocks/$id', {}));

  @override
  Future<void> unblock(String id) => change(() => api.delete('/me/blocks/$id'));

  @override
  Future<void> report(
    String id,
    String reason,
    String words, {
    bool campaign = false,
  }) => change(
    () => api.post('/reports', {
      'subject_type': campaign ? 'campaign' : 'user',
      'subject_id': id,
      'reason': reason == 'Something else' ? 'other' : reason.toLowerCase(),
      'description': words,
    }),
  );
}
