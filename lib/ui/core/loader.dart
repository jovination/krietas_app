import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/repositories/repositories.dart';

import 'kit.dart';

/// Loads one value for a page and remembers whether it is loading or failed.
class Loader<T> extends ChangeNotifier {
  Loader(this._load, {T? start, this.onValue, Future<T?> Function()? early})
    : _value = start,
      _hasValue = start != null {
    _known = start == null && early != null ? _show(early) : null;
    load();
  }

  /// Shows what was known before, unless the new answer is there already.
  Future<void> _show(Future<T?> Function() early) async {
    final T? old;
    try {
      old = await early();
    } on Object {
      return;
    }
    if (old == null || _hasValue || _gone) return;
    _value = old;
    _hasValue = true;
    notifyListeners();
  }

  late final Future<void>? _known;

  final Future<T> Function() _load;
  final ValueChanged<T>? onValue;
  T? _value;
  bool _failed = false;
  bool _offline = false;
  bool _gone = false;

  bool _hasValue;
  bool get hasValue => _hasValue;
  T? get value => _value;
  bool get failed => _failed;
  bool get offline => _offline;

  Future<void> load() async {
    if (_failed) {
      _failed = false;
      notifyListeners();
    }
    try {
      final v = await _load();
      _hasValue = true;
      _value = v;
      _offline = false;
      onValue?.call(v);
    } on Exception catch (e) {
      await _known;
      _failed = !_hasValue;
      _offline = e is OfflineException;
    } catch (e, stack) {
      // An answer the app does not understand must not load for ever.
      _failed = !_hasValue;
      _offline = false;
      FlutterError.reportError(
        FlutterErrorDetails(exception: e, stack: stack, library: 'Krietas'),
      );
    }
    if (!_gone) notifyListeners();
  }

  set value(T? v) {
    _hasValue = true;
    _value = v;
    notifyListeners();
  }

  @override
  void dispose() {
    _gone = true;
    super.dispose();
  }
}

/// Calls [then] when someone comes back to the app after a while. A short look
/// at another app changes nothing.
class Back with WidgetsBindingObserver {
  Back(this.then, {this.here}) {
    WidgetsBinding.instance.addObserver(this);
  }

  static Duration away = const Duration(minutes: 1);

  final VoidCallback then;

  /// The app went out of sight or came back.
  final ValueChanged<bool>? here;
  DateTime? _left;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        if (_left == null) here?.call(false);
        _left ??= DateTime.now();
      case AppLifecycleState.resumed:
        final left = _left;
        _left = null;
        if (left != null) here?.call(true);
        if (left != null && DateTime.now().difference(left) >= away) then();
      default:
    }
  }

  void dispose() => WidgetsBinding.instance.removeObserver(this);
}

/// Builds a page from a [Loader]. While loading, the same page is drawn from
/// [placeholder] as grey shapes, so every skeleton mirrors its own page.
class LoadPage<T> extends StatefulWidget {
  const LoadPage({
    super.key,
    required this.load,
    required this.placeholder,
    required this.builder,
    this.keep = false,
    bool quick = false,
  }) : quick = quick || keep;

  /// For main pages: coming back shows what was there at once and refreshes it
  /// quietly, instead of loading again.
  final bool keep;

  /// Shows what was known before while it loads. Not for forms and money,
  /// where old words or amounts would be acted on.
  final bool quick;

  static final _kept = Expando<Map<String, Object?>>();

  /// Drops everything that was kept, for example at log out.
  static void forget(DataChanges data) => _kept[data] = null;

  final Future<T> Function() load;
  final T placeholder;
  final Widget Function(BuildContext, T value, Loader<T> loader) builder;

  @override
  State<LoadPage<T>> createState() => _LoadPageState<T>();
}

class _LoadPageState<T> extends State<LoadPage<T>> {
  late final Loader<T> _loader = _make();

  Loader<T> _make() {
    final data = context.read<DataChanges>();
    final early = widget.quick && data is KnownBefore
        ? () => (data as KnownBefore).early(widget.load)
        : null;
    if (!widget.keep) return Loader(widget.load, early: early);
    final kept = LoadPage._kept[data] ??= {};
    final path = GoRouterState.of(context).uri.path;
    final old = kept[path];
    return Loader(
      widget.load,
      start: old is T ? old : null,
      onValue: (v) => kept[path] = v,
      early: early,
    );
  }

  late final StreamSubscription<void> _changes;
  bool _heard = false;
  static DateTime? _told;

  /// Old content without a word would look like the news.
  void _tellOffline() {
    if (!_loader.offline || !_loader.hasValue || !mounted) return;
    final now = DateTime.now(), told = _told;
    if (told != null && now.difference(told).inSeconds < 60) return;
    _told = now;
    toast(
      context,
      'You’re offline. This is from your last visit.',
      icon: KIcons.help,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Creates it now, while the page's address can be read.
    if (_heard) return;
    _heard = true;
    _loader.addListener(_tellOffline);
  }

  @override
  void initState() {
    super.initState();
    _changes = context.read<DataChanges>().changes.listen(
      (_) => _loader.load(),
    );
    if (widget.quick) _back = Back(_refresh);
  }

  Back? _back;

  /// The page someone comes back to gets the news without being asked.
  void _refresh() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _loader.load();
  }

  @override
  void dispose() {
    _changes.cancel();
    _back?.dispose();
    _loader.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _loader,
    builder: (context, _) {
      if (_loader.failed) {
        return ProblemPage(offline: _loader.offline, onRetry: _loader.load);
      }
      final v = _loader.value;
      return Skeleton(
        active: !_loader.hasValue,
        child: Builder(
          builder: (context) => widget.builder(
            context,
            _loader.hasValue ? v as T : widget.placeholder,
            _loader,
          ),
        ),
      );
    },
  );
}

class ProblemPage extends StatelessWidget {
  const ProblemPage({super.key, required this.onRetry, this.offline = false});

  final bool offline;

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => KPage(
    title: '',
    children: [
      const Gap(60),
      EmptyState(
        photos: offline
            ? const [Photos.limeCase, Photos.goldenHour, Photos.hero]
            : const [Photos.fourPhones, Photos.redPhone, Photos.limeCase],
        title: offline ? 'You’re offline' : 'That didn’t load',
        sub: offline
            ? 'Good time for chai. Your drafts are safe on this phone.'
            : 'Our fault, not yours. One more try usually does it.',
        action: 'Try again',
        onAction: onRetry,
      ),
    ],
  );
}
