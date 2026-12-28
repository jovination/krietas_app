import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'data/uploads/local_upload.dart';
import 'data/repositories/sample_repositories.dart';
import 'data/repositories/settings_repository.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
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
    final repositories = SampleRepositories(
      attachmentStore: await openAttachmentStore(),
    );
    runApp(
      KrietasApp(
        settings: await DeviceSettings.load(),
        repositories: repositories,
      ),
    );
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
