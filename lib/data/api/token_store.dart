import 'package:flutter/services.dart';

typedef Tokens = ({String access, String refresh});

/// Where the sign-in lives between launches.
abstract interface class TokenStore {
  Tokens? get tokens;
  Future<void> save(Tokens? tokens);
}

/// Kept for this run only, for tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.tokens]);

  @override
  Tokens? tokens;

  @override
  Future<void> save(Tokens? tokens) async => this.tokens = tokens;
}

/// The iPhone Keychain, or a file sealed with a key from the Android Keystore.
class DeviceTokenStore implements TokenStore {
  DeviceTokenStore._(this.tokens);

  static const _channel = MethodChannel('krietas/secrets');

  static Future<DeviceTokenStore> open() async {
    // The refresh token never holds a line break, so it separates the two.
    final parts = (await _channel.invokeMethod<String>('read') ?? '').split(
      '\n',
    );
    return DeviceTokenStore._(
      parts.length == 2 ? (access: parts.first, refresh: parts.last) : null,
    );
  }

  @override
  Tokens? tokens;

  @override
  Future<void> save(Tokens? tokens) async {
    this.tokens = tokens;
    await (tokens == null
        ? _channel.invokeMethod<void>('delete')
        : _channel.invokeMethod<void>(
            'write',
            '${tokens.access}\n${tokens.refresh}',
          ));
  }
}
