import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/models/models.dart';
import '../../domain/repositories/repositories.dart';
import '../../domain/use_cases/fees.dart';
import '../../domain/use_cases/format.dart';
import '../uploads/local_upload.dart';
import '../uploads/upload.dart';
import 'api_client.dart';
import 'api_json.dart';

/// Shared by all parts of the API version: who is signed in, people that were
/// already looked up, sent files and the signals pages listen to.
abstract class ApiStore implements DataChanges, KnownBefore {
  ApiStore(this.api, {this.readFile = readAttachment});

  final ApiClient api;

  /// Reads a file that was chosen on this phone.
  final Future<Uint8List> Function(String ref) readFile;

  final _changed = StreamController<void>.broadcast();
  final _problems = StreamController<String>.broadcast();

  /// Lists that count pages instead of using a cursor.
  Future<List<Json>> pages(String path, [Map<String, Object?>? query]) async {
    final all = <Json>[];
    for (var page = 1; ; page++) {
      final body = await api.get(path, {...?query, 'page': page, 'limit': 100});
      final rows = [
        for (final x in (body is Map ? body['items'] : body) as List)
          Json.from(x as Map),
      ];
      all.addAll(rows);
      // Some lists come plain, so a short page is their end.
      if (rows.isEmpty ||
          (body is Map ? body['has_more'] != true : rows.length < 100)) {
        break;
      }
    }
    return all;
  }

  @override
  Stream<void> get changes => _changed.stream;
  Stream<String> get problems => _problems.stream;

  void changed() => _changed.add(null);

  @override
  Future<T?> early<T>(Future<T> Function() load) => ApiClient.early(load);

  /// Runs something the person asked for. A problem is told to them and stops
  /// the page, so nothing says "Saved" when it was not.
  Future<T> change<T>(Future<T> Function() f) async {
    final value = await attempt(f);
    changed();
    return value;
  }

  /// Tells the person what went wrong, without loading pages again.
  Future<T> attempt<T>(Future<T> Function() f) async {
    try {
      return await f();
    } on OfflineException {
      _problems.add('You’re offline. Nothing was sent.');
      rethrow;
    } on ApiException catch (e) {
      _problems.add(e.message);
      rethrow;
    }
  }

  // Who is signed in ----------------------------------------------------------

  Json? _me;
  Future<Json> whoAmI() async {
    if (_me case final me?) return me;
    final me = await api.map('/me');
    // What is only known from before must not stand for the new answer.
    return ApiClient.isEarly ? me : _me = me;
  }

  Future<String> get myId async => (await whoAmI()).str('id');

  /// Empties everything that belongs to one person.
  void forgetPerson() {
    _me = null;
    _people.clear();
    _sent.clear();
    _ratesAt = null;
    unawaited(api.forgetAll());
  }

  void forgetMe() => _me = null;

  // Fees ----------------------------------------------------------------------

  DateTime? _ratesAt;
  void forgetRates() => _ratesAt = null;

  /// Loads the fees as they are set on the server, at most every ten minutes
  /// or [again].
  Future<void> rates({bool again = false}) async {
    final at = _ratesAt;
    if (!again && at != null && DateTime.now().difference(at).inMinutes < 10) {
      return;
    }
    final r = await api.map('/platform/commission-rates');
    int? limit(String key) => r[key] == null ? null : r.count(key);
    Fees.now = Fees.now.copyWith(
      brandPercent: r.decimal('brand_escrow_fee_percent'),
      creatorPercent: r.decimal('creator_fee_percent'),
      checkoutPercent: r.decimal('customer_checkout_fee_percent'),
      checkoutFixed: r.count('customer_checkout_fee_fixed'),
      providerPercent: r.decimal('checkout_provider_fee_percent'),
      providerFixed: r.count('checkout_provider_fee_fixed'),
      minWithdrawal: limit('min_withdrawal'),
      minDeposit: limit('min_deposit'),
      maxDeposit: limit('max_deposit'),
      minViews: limit('min_views'),
      maxViews: limit('max_views'),
      reviewDays: limit('review_days'),
      perView: limit('price_per_view'),
    );
    if (!ApiClient.isEarly) _ratesAt = DateTime.now();
  }

  // People --------------------------------------------------------------------

  static const _keepPeople = Duration(minutes: 5);
  final _people = <String, (DateTime, Future<Person>)>{};

  void forgetPeople() => _people.clear();

  Future<Person> _known(String id, Future<Person> Function() load) {
    final old = _people[id];
    if (old != null && DateTime.now().difference(old.$1) < _keepPeople) {
      return old.$2;
    }
    if (ApiClient.isEarly) return load();
    final person = load();
    _people[id] = (DateTime.now(), person);
    person.then<void>((_) {}, onError: (_) => _people.remove(id));
    return person;
  }

  /// Someone whose account was closed keeps the name that came with the row.
  Future<Person> creator(String id, {String name = 'Creator'}) =>
      _known(id, () async {
        try {
          return creatorPerson(await api.map('/creators/$id'));
        } on ApiException {
          return Person(id: id, name: name, handle: '', photo: '');
        }
      });

  Future<Person> brand(String id, {String name = 'Brand'}) => _known(
    id,
    () async {
      try {
        return brandPerson(await api.map('/brands/$id'));
      } on ApiException {
        return Person(id: id, name: name, handle: '', photo: '', isBrand: true);
      }
    },
  );

  Person creatorPerson(Json c, {double? er, List<Work> portfolio = const []}) {
    final id = c.str('user_id', c.str('id'));
    final min = c.count('price_min'), max = c.count('price_max');
    final rating = c.decimal('rating_avg');
    final username = c.str('username');
    return Person(
      id: id,
      name: c.str('name', username.isEmpty ? 'Creator' : username),
      handle: username.isEmpty ? '' : '@$username',
      photo: api.link(c.text('avatar_url')),
      verified: c['trusted_verified'] == null
          ? c.flag('verified')
          : c.flag('trusted_verified'),
      city: c.str('location'),
      about: c.str('tagline', c.strings('categories').take(2).join(' and ')),
      bio: c.str('bio'),
      stats: [
        (shortCount(c.count('followers')), 'Followers'),
        if (er != null) (percent(er), 'ER'),
        if (rating != null && rating > 0) (rating.toStringAsFixed(1), 'Rating'),
        ('${c.count('completed_gigs')}', 'Gigs done'),
      ],
      portfolio: portfolio,
      priceRange: max > 0 ? (min, max) : null,
    );
  }

  Person brandPerson(Json b, {int? campaigns}) => Person(
    id: b.str('user_id', b.str('id')),
    name: b.str('name', 'Brand'),
    handle: b.str('industry'),
    photo: api.link(b.text('logo_url')),
    verified: b['trusted_verified'] == null
        ? b.flag('verified')
        : b.flag('trusted_verified'),
    isBrand: true,
    city: b.str('location'),
    about: b.str('industry', b.str('tagline')),
    bio: b.str('description', b.str('tagline')),
    website: b.text('website'),
    // Only a brand's own page brings these figures, not lists of brands.
    stats: [
      if (b['total_spent'] != null)
        ('TZS ${short(b.count('total_spent'))}', 'Budget spent'),
      if (b['campaigns_count'] != null)
        ('${b.count('campaigns_count')}', 'Campaigns')
      else if (campaigns != null)
        ('$campaigns', 'Campaigns'),
      if (b['hired_creators'] != null)
        ('${b.count('hired_creators')}', 'Hired creators'),
    ],
  );

  // Campaigns -----------------------------------------------------------------

  Campaign campaignFrom(Json c, {Person? brand}) {
    final day = DateTime.tryParse(c.str('deadline'));
    final least = c.count('min_followers');
    return Campaign(
      id: c.str('id'),
      title: c.str('title', 'Campaign'),
      brand:
          brand ??
          Person(
            id: c.str('brand_id'),
            name: c.str('brand_name', 'Brand'),
            handle: c.str('brand_industry'),
            photo: api.link(c.text('brand_logo_url')),
            verified: c.flag('brand_verified'),
            isBrand: true,
          ),
      photo: api.link(c.text('thumbnail_url')),
      min: c.count('budget_min'),
      max: c.count('budget_max'),
      closes: day == null ? 'when full' : shortDay(day),
      deadline: day == null ? '' : longDay(day),
      category: c.str('category'),
      platforms: c.platforms('platforms'),
      creators: c.count('creators_needed', 1),
      followers: least == 0
          ? 'Any number of followers'
          : '${groupDigits(least)}+ followers',
      minFollowers: least == 0 ? '' : groupDigits(least),
      brief: c.str('description'),
      needs: c.strings('requirements'),
      contentTypes: c
          .str('content_type')
          .split(',')
          .map((x) => x.trim())
          .where((x) => x.isNotEmpty)
          .toList(),
    );
  }

  Future<Campaign> campaign(String id) async =>
      campaignFrom(await api.map('/campaigns/$id'));

  // Files ---------------------------------------------------------------------

  /// The API keeps files up to this size.
  static const maxFile = 10 * 1024 * 1024;

  /// Files that already arrived, so a second try does not send them again.
  final _sent = <String, ({String key, String url})>{};

  static const _types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'pdf': 'application/pdf',
    'mp4': 'video/mp4',
    'zip': 'application/zip',
    'txt': 'text/plain',
    'doc': 'application/msword',
    'docx':
        'application/vnd.openxmlformats-officedocument'
        '.wordprocessingml.document',
  };

  static String typeOf(String name) =>
      _types[name.split('.').last.toLowerCase()] ?? 'application/octet-stream';

  /// Sends a file from this phone and returns its key.
  Future<String> sendFile(String ref, String purpose) async =>
      (await _send(ref, purpose)).key;

  Future<({String key, String url})> _send(String ref, String purpose) async {
    final known = _sent['$purpose $ref'];
    if (known != null) return known;
    var name = Uri.decodeComponent(attachmentName(ref));
    var bytes = await readFile(ref);
    if (RegExp(
      r'\.(heic|heif|avif|bmp)$',
      caseSensitive: false,
    ).hasMatch(name)) {
      bytes = await _asPng(bytes);
      name = name.replaceFirst(RegExp(r'\.\w+$'), '.png');
    }
    if (bytes.length > maxFile) {
      throw ApiException('$name is bigger than 10 MB. Choose a smaller file.');
    }
    final type = typeOf(name);
    if (type == 'application/octet-stream') {
      throw ApiException(
        '$name can’t be sent. Use a JPG, PNG, WebP, MP4, PDF or ZIP file.',
      );
    }
    return _sent['$purpose $ref'] = await api.upload(
      purpose,
      name,
      bytes,
      type,
    );
  }

  /// iPhones take pictures in a kind that browsers cannot show.
  static Future<Uint8List> _asPng(Uint8List bytes) async {
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    final codec = await ui.instantiateImageCodecWithSize(
      buffer,
      getTargetSize: (w, h) => w <= 1800 && h <= 1800
          ? const ui.TargetImageSize()
          : w > h
          ? const ui.TargetImageSize(width: 1800)
          : const ui.TargetImageSize(height: 1800),
    );
    final image = (await codec.getNextFrame()).image;
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    codec.dispose();
    return data!.buffer.asUint8List();
  }

  /// An address for a picture on a profile or campaign. Pictures that are on
  /// the web already stay as they are.
  Future<String> sendPicture(String ref, String purpose) async =>
      isLocalAttachment(ref) ? (await _send(ref, purpose)).url : ref;
}

/// Loads several things at once, a few at a time.
Future<List<R>> each<T, R>(
  Iterable<T> items,
  Future<R> Function(T) load, {
  int atOnce = 6,
}) async {
  final all = items.toList();
  final out = <R>[];
  for (var i = 0; i < all.length; i += atOnce) {
    out.addAll(await Future.wait(all.skip(i).take(atOnce).map(load)));
  }
  return out;
}
