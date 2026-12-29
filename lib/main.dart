import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:http/io_client.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'data/api/api_client.dart';
import 'data/api/api_repositories.dart';
import 'data/api/saved_answers.dart';
import 'data/api/token_store.dart';
import 'data/repositories/sample_repositories.dart';
import 'data/repositories/settings_repository.dart';
import 'data/uploads/local_upload.dart';
import 'domain/repositories/repositories.dart';

/// The Krietas API. The app uses the live one unless another is set:
/// flutter run --dart-define=KRIETAS_API=http://127.0.0.1:8000/api/v1
/// The made-up people and numbers of the design show with:
/// flutter run --dart-define=KRIETAS_API=sample
const _api = String.fromEnvironment(
  'KRIETAS_API',
  defaultValue: 'https://krietas.com/api/v1',
);

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  // Problems with the API were already shown, so they are not crashes.
  PlatformDispatcher.instance.onError = (error, _) =>
      error is ApiException || error is OfflineException;
  // Keep the phone's own launch screen, which shows the same logo, until ours
  // is ready to draw. Without this the logo blinks.
  binding.deferFirstFrame();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  const logo = SvgAssetLoader('assets/brand/wordmark.svg');
  try {
    await svg.cache.putIfAbsent(
      logo.cacheKey(null),
      () => logo.loadBytes(null),
    );
  } finally {
    await _openApp();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    binding.allowFirstFrame();
  }
}

Future<void> _openApp() async {
  try {
    final settings = await DeviceSettings.load();
    final AppData repositories;
    if (_api == 'sample') {
      repositories = SampleRepositories(
        attachmentStore: await openAttachmentStore(),
      );
    } else {
      final (tokens, saved) = await (
        DeviceTokenStore.open(),
        SavedAnswers.open(),
      ).wait;
      // A sign-in from a restored backup or from the sample app leads nowhere.
      if (tokens.tokens == null) {
        await settings.setRole(null);
        await saved.wipe();
      }
      // Opening a line takes longer than most answers, so lines stay open.
      final lines = HttpClient()
        ..idleTimeout = const Duration(seconds: 90)
        ..connectionTimeout = const Duration(seconds: 15);
      repositories = ApiRepositories(
        ApiClient(
          Uri.parse(_api),
          tokens,
          client: IOClient(lines),
          saved: saved,
        ),
      );
    }
    runApp(KrietasApp(settings: settings, repositories: repositories));
  } catch (_) {
    // Leave existing private data untouched if protected storage is locked or unreadable.
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Local data could not be opened.'),
                  TextButton(
                    onPressed: _openApp,
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
