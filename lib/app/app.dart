import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../data/api/api_creator.dart' show appRoute;
import '../data/exports/export_service.dart';
import '../data/previews/file_preview_service.dart';
import '../data/push/push.dart';
import '../data/repositories/sample_repositories.dart';
import '../data/uploads/local_upload.dart';
import '../domain/models/models.dart';
import '../domain/repositories/admin_repository.dart';
import '../domain/repositories/brand_repository.dart';
import '../domain/repositories/earn_repository.dart';
import '../domain/repositories/mobile_money.dart';
import '../domain/repositories/repositories.dart';
import '../ui/core/kit.dart';
import '../ui/core/theme/app_theme.dart';
import 'build_config.dart';
import 'phone_alerts.dart';
import 'public_website.dart';
import 'router.dart';
import 'session.dart';

/// Connects repositories, session, routes and themes.
class KrietasApp extends StatefulWidget {
  const KrietasApp({
    super.key,
    required this.settings,
    this.repositories,
    this.start = '/',
    this.push = const NoPush(),
    this.version = '',
    this.openWebsite = openInBrowser,
    this.uploads = const LocalUploadService(),
    this.exports = const DeviceExportService(),
    this.previews = const DevicePreviewService(),
  });

  final SettingsRepository settings;

  /// Sample data when left out.
  final AppData? repositories;
  final String start;
  final Push push;

  /// Version of the app, to see if it still works. Empty skips that.
  final String version;
  final UploadService uploads;
  final ExportService exports;
  final FilePreviewService previews;
  final OpenWebsite openWebsite;

  @override
  State<KrietasApp> createState() => _KrietasAppState();
}

class _KrietasAppState extends State<KrietasApp> {
  late final AppData _data = widget.repositories ?? SampleRepositories();
  late final _alerts = PhoneAlerts(widget.push, widget.settings, _data);
  late final _session = Session(
    widget.settings,
    _data,
    alerts: _alerts,
    version: widget.version,
  );
  late final GoRouter _router = buildRouter(_session, start: widget.start);
  late final StreamSubscription<String> _problems;
  late final StreamSubscription<String> _tapped;

  /// Opens the page a notification is about.
  void _show(String? href) {
    final role = _session.role;
    if (!mounted || href == null || href.isEmpty || role == null) return;
    _router.go(
      role == Role.admin && !BuildConfig.admin
          ? _session.home
          : appRoute(role, href),
    );
  }

  @override
  void initState() {
    super.initState();
    _tapped = widget.push.opened.listen(_show);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => unawaited(widget.push.first().then(_show)),
    );
    _problems = _data.problems.listen((text) {
      final overlay = _router.routerDelegate.navigatorKey.currentState?.overlay;
      if (overlay != null) toastOn(overlay, text, icon: KIcons.help);
    });
  }

  @override
  void dispose() {
    _problems.cancel();
    _router.dispose();
    _session.dispose();
    _alerts.dispose();
    _tapped.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<OpenWebsite>.value(value: widget.openWebsite),
      Provider<UploadService>.value(value: widget.uploads),
      Provider<ExportService>.value(value: widget.exports),
      Provider<FilePreviewService>.value(value: widget.previews),
      Provider<AppData>.value(value: _data),
      Provider<AuthRepository>.value(value: _data),
      Provider<AccountRepository>.value(value: _data),
      Provider<BrandRepository>.value(value: _data),
      Provider<AdminRepository>.value(value: _data),
      Provider<EarnRepository>.value(value: _data),
      Provider<ProfileRepository>.value(value: _data),
      Provider<FeedRepository>.value(value: _data),
      Provider<CampaignRepository>.value(value: _data),
      Provider<WorkRepository>.value(value: _data),
      Provider<MobileMoney>.value(value: _data.mobileMoney),
      Provider<MoneyRepository>.value(value: _data),
      Provider<WalletRepository>.value(value: _data),
      Provider<ChatRepository>.value(value: _data.messages),
      Provider<DataChanges>.value(value: _data),
      ChangeNotifierProvider.value(value: _session),
      ChangeNotifierProvider.value(value: _alerts),
    ],
    child: ListenableBuilder(
      listenable: _session,
      builder: (context, _) => MaterialApp.router(
        title: 'Krietas',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.of(Brightness.light),
        darkTheme: AppTheme.of(Brightness.dark),
        themeMode: switch (_session.theme) {
          'light' => ThemeMode.light,
          'dark' => ThemeMode.dark,
          _ => ThemeMode.system,
        },
        scrollBehavior: const _Scroll(),
        routerConfig: _router,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: Theme.of(context).brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: child!,
        ),
      ),
    ),
  );
}

/// Pages stop at their ends everywhere, and can be dragged with a mouse.
class _Scroll extends MaterialScrollBehavior {
  const _Scroll();

  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const TopBounce(top: false);

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}
