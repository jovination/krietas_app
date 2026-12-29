import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/repositories/repositories.dart';

/// The passkeys of the phone. Both take the options of the server and give
/// the answer for it, or null when the person closed the phone's question.
abstract interface class Passkeys {
  Future<Map<String, Object?>?> use(Map<String, Object?> options);
  Future<Map<String, Object?>?> create(Map<String, Object?> options);
}

class PhonePasskeys implements Passkeys {
  const PhonePasskeys();

  static const _phone = MethodChannel('krietas/passkeys');

  @override
  Future<Map<String, Object?>?> use(Map<String, Object?> options) => _ask(
    'use',
    options,
    'There is no Krietas passkey on this phone. Use an email code.',
  );

  @override
  Future<Map<String, Object?>?> create(Map<String, Object?> options) =>
      _ask('create', options, 'The passkey could not be saved on this phone.');

  Future<Map<String, Object?>?> _ask(
    String what,
    Map<String, Object?> options,
    String problem,
  ) async {
    try {
      final answer = await _phone.invokeMethod<String>(
        what,
        jsonEncode(options),
      );
      if (answer == null) return null;
      return (jsonDecode(answer) as Map).cast<String, Object?>();
    } on PlatformException {
      throw ApiException(problem);
    } on MissingPluginException {
      throw ApiException(problem);
    }
  }
}
