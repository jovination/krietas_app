import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../app/build_config.dart';

/// Notifications that arrive while the app is closed.
abstract interface class Push {
  /// False when this build has no push service.
  bool get available;

  /// Whether the phone lets the app show notifications.
  Future<bool> allowed();

  /// Asks the person. The phone shows its question only once.
  Future<bool> ask();

  /// The address of this phone. Null while the phone doesn't have one.
  Future<String?> token();

  /// The address changed, or came later.
  Stream<String> get tokens;

  /// Nothing more arrives on this phone until [token] is asked again.
  Future<void> forget();

  /// The page of a notification that was tapped.
  Stream<String> get opened;

  /// The page of the notification that started the app.
  Future<String?> first();
}

class NoPush implements Push {
  const NoPush();

  @override
  bool get available => false;
  @override
  Future<bool> allowed() async => false;
  @override
  Future<bool> ask() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokens => const Stream.empty();
  @override
  Future<void> forget() async {}
  @override
  Stream<String> get opened => const Stream.empty();
  @override
  Future<String?> first() async => null;
}

class FirebasePush implements Push {
  FirebasePush._();

  /// [NoPush] when the build has no Firebase project, or it can't start.
  static Future<Push> open() async {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final app = ios
        ? BuildConfig.firebaseIosApp
        : BuildConfig.firebaseAndroidApp;
    final key = ios
        ? BuildConfig.firebaseIosKey
        : BuildConfig.firebaseAndroidKey;
    final phone = ios || defaultTargetPlatform == TargetPlatform.android;
    if (!phone || app.isEmpty || key.isEmpty) return const NoPush();
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: key,
          appId: app,
          messagingSenderId: BuildConfig.firebaseSender,
          projectId: BuildConfig.firebaseProject,
          iosBundleId: ios ? 'com.krietas.app' : null,
        ),
      );
      // The app shows its own news while it is open.
      return FirebasePush._();
    } on Object {
      return const NoPush();
    }
  }

  final _messages = FirebaseMessaging.instance;

  @override
  bool get available => true;

  static bool _yes(NotificationSettings s) => const {
    AuthorizationStatus.authorized,
    AuthorizationStatus.provisional,
  }.contains(s.authorizationStatus);

  @override
  Future<bool> allowed() async =>
      _yes(await _messages.getNotificationSettings());

  @override
  Future<bool> ask() async => _yes(await _messages.requestPermission());

  @override
  Future<String?> token() async {
    try {
      // The server sends to tokens. The newer call gives something else.
      // ignore: deprecated_member_use
      return await _messages.getToken();
    } on FirebaseException {
      // Apple's address comes a moment later, and then [tokens] tells.
      return null;
    }
  }

  @override
  // The server sends to tokens. The newer call gives something else.
  // ignore: deprecated_member_use
  Stream<String> get tokens => _messages.onTokenRefresh;

  @override
  Future<void> forget() async {
    try {
      // The server sends to tokens. The newer call gives something else.
      // ignore: deprecated_member_use
      await _messages.deleteToken();
    } on FirebaseException {
      // Without a connection it stays. The server forgets this phone too.
    }
  }

  static String _page(RemoteMessage m) => '${m.data['href'] ?? ''}';

  @override
  Stream<String> get opened => FirebaseMessaging.onMessageOpenedApp.map(_page);

  @override
  Future<String?> first() async {
    final m = await _messages.getInitialMessage();
    return m == null ? null : _page(m);
  }
}
