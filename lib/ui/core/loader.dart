import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../domain/repositories/repositories.dart';

import 'kit.dart';

/// Loads one value for a page and remembers whether it is loading or failed.
class Loader<T> extends ChangeNotifier {
  Loader(this._load, {T? start, this.onValue})
    : _value = start,
      _hasValue = start != null {
    load();
  }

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
      onValue?.call(v);
    } on Exception catch (e) {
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

/// Builds a page from a [Loader]. While loading, the same page is drawn from
/// [placeholder] as grey shapes, so every skeleton mirrors its own page.
class LoadPage<T> extends StatefulWidget {
  const LoadPage({
    super.key,
    required this.load,
    required this.placeholder,
    required this.builder,
    this.keep = false,
  });

  /// For main pages: coming back shows what was there at once and refreshes it
  /// quietly, instead of loading again.
  final bool keep;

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
    if (!widget.keep) return Loader(widget.load);
    final kept = LoadPage._kept[context.read<DataChanges>()] ??= {};
    final path = GoRouterState.of(context).uri.path;
    final old = kept[path];
    return Loader(
      widget.load,
      start: old is T ? old : null,
      onValue: (v) => kept[path] = v,
    );
  }

  late final StreamSubscription<void> _changes;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Creates it now, while the page's address can be read.
    _loader;
  }

  @override
  void initState() {
    super.initState();
    _changes = context.read<DataChanges>().changes.listen(
      (_) => _loader.load(),
    );
  }

  @override
  void dispose() {
    _changes.cancel();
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
