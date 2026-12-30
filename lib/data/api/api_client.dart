import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../../domain/repositories/repositories.dart';
import 'api_json.dart';
import 'aside.dart';
import 'saved_answers.dart';
import 'token_store.dart';

/// Talks to the Krietas API: adds the sign-in, renews it when it runs out and
/// turns every problem into words that can be shown.
class ApiClient {
  ApiClient(
    this.base,
    this.tokens, {
    http.Client? client,
    Uri? site,
    SavedAnswers? saved,
  }) : _http = client ?? http.Client(),
       saved = saved ?? SavedAnswers(),
       site = site ?? Uri.parse('https://krietas.com');

  /// Ends in /api/v1.
  final Uri base;

  /// Pictures that ship with the website have an address relative to this.
  final Uri site;
  final TokenStore tokens;
  final http.Client _http;

  /// The sign-in ran out and could not be renewed.
  void Function()? onSignedOut;

  static const _wait = Duration(seconds: 30);

  /// Pages that open together often need the same list, so an answer is used
  /// again for a moment. Any change empties this.
  static const _fresh = Duration(seconds: 4);
  final _answers = <String, (DateTime, Future<dynamic>)>{};

  /// The last answers, for [early].
  final SavedAnswers saved;

  /// Counts changes, so an answer from before one is not kept after it.
  int _age = 0;
  int get age => _age;

  /// Answers as they came, for as long as someone uses them.
  static final _raw = Expando<String>();

  /// The next look at [path] asks again, because something there is new.
  void renew(String path) => _answers.removeWhere(
    (address, _) => Uri.parse(address).path.endsWith(path),
  );

  void forget() {
    _age++;
    _answers.clear();
    saved.clear();
  }

  /// Someone signed out, so nothing of theirs stays on the phone.
  Future<void> forgetAll() {
    forget();
    return saved.wipe();
  }

  static const _early = #krietasEarly;

  /// Whether the code that runs now only wants what is already known.
  static bool get isEarly => Zone.current[_early] == true;

  /// Runs [load] on the last answers alone. Null when one is missing.
  static Future<T?> early<T>(Future<T> Function() load) {
    final done = Completer<T?>();
    void end(T? value) {
      if (!done.isCompleted) done.complete(value);
    }

    runZonedGuarded(
      () => unawaited(load().then(end, onError: (Object _) => end(null))),
      (_, _) => end(null),
      zoneValues: {_early: true},
    );
    return done.future;
  }

  Uri _uri(String path, [Map<String, Object?>? query]) {
    final all = {
      for (final MapEntry(:key, :value) in (query ?? const {}).entries)
        if (value != null)
          key: value is List ? value.map((v) => '$v').toList() : '$value',
    };
    return base.replace(
      path: '${base.path}$path',
      queryParameters: all.isEmpty ? null : all,
    );
  }

  /// Places where platforms keep pictures. Their addresses stop working after
  /// a while, so the server fetches and keeps the pictures.
  static final _platformPictures = RegExp(
    r'(^|\.)(fbcdn\.net|cdninstagram\.com|fbsbx\.com|tiktokcdn(-us|-eu)?\.com|'
    r'tiktokv\.com|muscdn\.com|byteoversea\.com|ibyteimg\.com)$',
  );

  String _picture(String address, String? post) {
    final uri = Uri.tryParse(address);
    if (uri == null || !_platformPictures.hasMatch(uri.host)) return address;
    return '${_uri('/media/social-thumbnail', {'url': address, 'v': 3, if (post != null && post.isNotEmpty) 'post_url': post})}';
  }

  /// Makes an address from the API usable in the app. [post] is the post that
  /// a picture belongs to, to find the picture again when it moved.
  String link(String? address, {String? post}) {
    if (address == null || address.isEmpty) return '';
    if (address.startsWith('http')) return _picture(address, post);
    final from = address.startsWith('/api/') ? base : site;
    return from.resolve(address).toString();
  }

  Future<dynamic> get(String path, [Map<String, Object?>? query]) {
    final uri = _uri(path, query);
    if (isEarly) {
      return saved.has('$uri')
          ? saved.read('$uri')
          : Future.error(const _NotKnown());
    }
    final now = DateTime.now();
    final old = _answers['$uri'];
    if (old != null && now.difference(old.$1) < _fresh) return old.$2;
    final answer = _send(() => http.Request('GET', uri), again: true);
    _answers['$uri'] = (now, answer);
    final age = _age;
    answer.then<void>(
      (body) {
        if (age != _age) return;
        saved.save(path, '$uri', body, body == null ? null : _raw[body]);
      },
      // A failure must not be remembered.
      onError: (_) {
        if (age == _age) _answers.remove('$uri');
      },
    );
    return answer;
  }

  Future<Json> map(String path, [Map<String, Object?>? query]) async =>
      Json.from(await get(path, query) as Map);

  /// A list, whether the API sends it plain or under "items".
  Future<List<Json>> list(String path, [Map<String, Object?>? query]) async {
    final body = await get(path, query);
    return [
      for (final x in (body is Map ? body['items'] : body) as List)
        Json.from(x as Map),
    ];
  }

  /// Everything behind a list that comes in pages.
  Future<List<Json>> all(String path, [Map<String, Object?>? query]) async {
    final found = <Json>[];
    String? cursor;
    // The end is the API's to say. A cursor that comes back is broken.
    final seen = <String?>{};
    while (seen.add(cursor)) {
      final body = await map(path, {...?query, 'cursor': cursor});
      found.addAll(body.rows('items'));
      cursor = body['next_cursor']?.toString();
      if (cursor == null || body['has_more'] == false) break;
    }
    return found;
  }

  Future<dynamic> post(String path, [Object? body, Duration? wait]) =>
      write('POST', path, body: body, wait: wait);

  Future<dynamic> patch(String path, [Object? body]) =>
      write('PATCH', path, body: body);

  Future<dynamic> put(String path, [Object? body]) =>
      write('PUT', path, body: body);

  Future<dynamic> delete(String path, [Map<String, Object?>? query]) =>
      write('DELETE', path, query: query);

  Future<dynamic> write(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    Map<String, String> headers = const {},
    Duration? wait,
  }) async {
    try {
      return await _send(() {
        final request = http.Request(method, _uri(path, query))
          ..headers.addAll(headers);
        if (body != null) {
          request
            ..headers['content-type'] = 'application/json'
            ..body = jsonEncode(body);
        }
        return request;
      }, wait: wait);
    } finally {
      // A message or a read notification changes nothing on other pages.
      if (_quiet.hasMatch(path)) {
        _answers.clear();
        saved.drop(_quiet);
      } else {
        forget();
      }
    }
  }

  static final _quiet = RegExp(r'^/(conversations|notifications)(/|$)');

  /// Sends a file and returns its key and where it can be read.
  Future<({String key, String url})> upload(
    String purpose,
    String name,
    Uint8List bytes,
    String type,
  ) async {
    const mark = 'krietas-app-file-boundary-7d1f';
    final safe = name.replaceAll(RegExp(r'["\r\n]'), '_');
    final body = BytesBuilder(copy: false)
      ..add(
        utf8.encode(
          '--$mark\r\ncontent-disposition: form-data; name="purpose"\r\n\r\n'
          '$purpose\r\n--$mark\r\ncontent-disposition: form-data; '
          'name="file"; filename="$safe"\r\ncontent-type: $type\r\n\r\n',
        ),
      )
      ..add(bytes)
      ..add(utf8.encode('\r\n--$mark--\r\n'));
    final whole = body.takeBytes();
    final answer = await _send(
      () => http.Request('POST', _uri('/files/upload'))
        ..headers['content-type'] = 'multipart/form-data; boundary=$mark'
        ..bodyBytes = whole,
      wait: const Duration(minutes: 3),
    );
    final saved = Json.from(answer as Map);
    return (key: saved.str('object_key'), url: saved.str('file_url'));
  }

  Future<dynamic> _send(
    http.BaseRequest Function() make, {
    Duration? wait,
    bool again = false,
  }) async {
    final used = tokens.tokens?.access;
    http.Response answer;
    try {
      answer = await _once(make(), used, wait ?? _wait);
    } on OfflineException {
      // A line that was kept open may have closed. Reading twice is harmless,
      // sending twice is not.
      if (!again) rethrow;
      answer = await _once(make(), used, wait ?? _wait);
    }
    if (answer.statusCode == 401 && used != null) {
      // Another request may have renewed it already.
      if (tokens.tokens?.access == used) await _renew();
      answer = await _once(make(), tokens.tokens?.access, wait ?? _wait);
    }
    return _read(answer);
  }

  Future<http.Response> _once(
    http.BaseRequest request,
    String? access,
    Duration wait,
  ) async {
    request.headers['accept'] = 'application/json';
    if (access != null) request.headers['authorization'] = 'Bearer $access';
    try {
      return await http.Response.fromStream(
        await _http.send(request).timeout(wait),
      ).timeout(wait);
    } on http.ClientException {
      throw const OfflineException();
    } on TimeoutException {
      throw const ApiException('That took too long. Please try again.');
    } on ApiException {
      rethrow;
    } on Exception {
      // A socket or certificate error, which package:http lets through.
      throw const OfflineException();
    }
  }

  /// The sign-in for a line that stays open, renewed when it is about to end.
  /// Null when nobody is signed in.
  Future<String?> access() async {
    final now = tokens.tokens?.access;
    if (now != null && _ending(now)) await _renew();
    return tokens.tokens?.access;
  }

  static bool _ending(String access) {
    try {
      final body = jsonDecode(
        utf8.decode(
          base64Url.decode(base64Url.normalize(access.split('.')[1])),
        ),
      );
      final end = DateTime.fromMillisecondsSinceEpoch(
        ((body as Map)['exp'] as num).toInt() * 1000,
      );
      return end.difference(DateTime.now()) < const Duration(seconds: 30);
    } on Object {
      // Not a token that can be read. The server decides.
      return false;
    }
  }

  Future<void>? _renewing;

  Future<void> _renew() => _renewing ??= () async {
    final old = tokens.tokens;
    try {
      if (old == null) return;
      final answer = await _once(
        http.Request('POST', _uri('/auth/refresh'))
          ..headers['content-type'] = 'application/json'
          ..body = jsonEncode({'refresh_token': old.refresh}),
        null,
        _wait,
      );
      if (answer.statusCode == 200) {
        final body = Json.from(jsonDecode(answer.body) as Map);
        await tokens.save((
          access: body.str('access_token'),
          refresh: body.str('refresh_token', old.refresh),
        ));
      } else if (answer.statusCode < 500 && answer.statusCode != 429) {
        // Busy servers say 5xx or 429, which is no reason to sign out.
        await tokens.save(null);
        await forgetAll();
        onSignedOut?.call();
      }
    } finally {
      _renewing = null;
    }
  }();

  static Future<dynamic> _read(http.Response answer) async {
    final code = answer.statusCode;
    Object? body;
    try {
      if (answer.bodyBytes.isNotEmpty) {
        final whole = await decodeAnswer(answer.bodyBytes);
        body = whole.value;
        if (body is Map || body is List) _raw[body!] = whole.text;
      }
    } on FormatException {
      if (code < 400) {
        throw const ApiException('Krietas sent an answer we can’t read.');
      }
    }
    if (code < 400) return body;
    throw ApiException(
      code >= 500
          ? 'Krietas is having trouble right now. Please try again soon.'
          : code == 429
          ? 'Too many tries. Wait a minute and try again.'
          : _words(body is Map ? body['detail'] : null) ??
                'That didn’t work. Please try again.',
      status: code,
    );
  }

  /// The API explains a problem as a sentence, a list or a map.
  static String? _words(Object? detail) => switch (detail) {
    final String s when s.isNotEmpty => s,
    final List<Object?> many when many.isNotEmpty =>
      many.map((x) => _words(x)).nonNulls.join('. '),
    {'msg': final String s} => s.replaceFirst('Value error, ', ''),
    {'message': final String s} => s,
    {'detail': final Object? s} => _words(s),
    _ => null,
  };
}

/// This question was not asked before.
class _NotKnown implements Exception {
  const _NotKnown();
}
