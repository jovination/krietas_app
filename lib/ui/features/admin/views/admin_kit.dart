import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../domain/models/admin_numbers.dart';
import '../../../../domain/models/admin_page.dart';
import '../../../core/kit.dart';
import '../../account/views/two_step.dart';
import '../../money/views/money_views.dart';
import '../view_models/pages.dart';
import 'campaign_budget_filter.dart';

/// "TZS 1.39M" with a softer "TZS".
class ShortMoney extends StatelessWidget {
  const ShortMoney(
    this.value, {
    super.key,
    this.size = 32,
    this.color,
    this.currencyOpacity = .5,
  });

  final int value;
  final double size, currencyOpacity;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        KText('TZS ', h(size), color: c.withValues(alpha: currencyOpacity)),
        KText(short(value), h(size), color: c),
      ],
    );
  }
}

/// Round arrow in the corner of a number card.
class GoDot extends StatelessWidget {
  const GoDot({super.key, this.dark = false});

  final bool dark;

  @override
  Widget build(BuildContext context) => IconDot(
    KIcons.arrowUpRight,
    size: 40,
    iconSize: 20,
    bg: dark ? Colors.black : Brand.green,
    fg: dark ? Colors.white : Colors.black,
  );
}

/// Overlapping round photos.
class Faces extends StatelessWidget {
  const Faces(this.photos, {super.key, this.size = 40, this.ring});

  final List<String> photos;
  final double size;
  final Color? ring;

  @override
  Widget build(BuildContext context) => photos.isEmpty
      ? const SizedBox()
      : SizedBox(
          width: size + (photos.length - 1) * (size - 12),
          height: size,
          child: Stack(
            children: [
              for (final (i, p) in photos.indexed)
                Positioned(
                  left: i * (size - 12),
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Skeleton.of(context)
                            ? Colors.transparent
                            : ring ?? context.k.card,
                        width: 2,
                      ),
                    ),
                    child: Photo.round(p, size - 4),
                  ),
                ),
            ],
          ),
        );
}

/// Time or amount above a status badge, at the end of a row.
class RowEnd extends StatelessWidget {
  const RowEnd(this.text, this.badge, {super.key});

  final String text;
  final Widget badge;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.end,
    spacing: 2,
    children: [KText(text, b(15)), badge],
  );
}

/// One choice in the filter sheet: it hides items, orders them, or neither.
typedef Pick<T> = ({
  String name,
  bool Function(T)? test,
  int Function(T, T)? order,
});

Pick<T> anyOf<T>(String name) => (name: name, test: null, order: null);
Pick<T> only<T>(String name, bool Function(T) test) =>
    (name: name, test: test, order: null);
Pick<T> sorted<T>(String name, int Function(T, T) order) =>
    (name: name, test: null, order: order);

/// Every list the team works through: search, chips, a filter sheet and rows
/// grouped by day. With [wallet] it takes the money look.
class AdminList<T> extends StatefulWidget {
  const AdminList({
    super.key,
    required this.title,
    required this.load,
    required this.placeholder,
    required this.row,
    this.chips = const {},
    this.hint,
    this.text,
    this.filters = const {},
    this.campaignBudget,
    this.filterAction = 'Show results',
    this.group,
    this.cards = false,
    this.header,
    this.wallet,
    this.action,
    this.footer = const [],
    this.what = 'Items',
    this.sorts = const {},
    this.asks = const {},
  });

  /// What a chip, filter or order asks the API for, by its name. Lists that
  /// come whole are searched here instead.
  final Map<String, Map<String, Object>> asks;

  /// Ways to order the list. The first one is used until another is chosen.
  final Map<String, int Function(T, T)> sorts;

  final String title, filterAction, what;
  final Future<List<T>> Function(AdminSearch) load;
  final List<T> placeholder;
  final Widget Function(BuildContext, T) row;
  final Map<String, bool Function(T)> chips;
  final String? hint;

  /// What the search looks through.
  final String Function(T)? text;
  final Map<String, List<Pick<T>>> filters;
  final int Function(T)? campaignBudget;
  final String Function(T)? group;

  /// Rows bring their own card.
  final bool cards;
  final List<Widget> Function(BuildContext, AdminPage<T>)? header, wallet;
  final Widget? action;
  final List<Widget> footer;

  @override
  State<AdminList<T>> createState() => _AdminListState<T>();
}

class _AdminListState<T> extends State<AdminList<T>> {
  late String _chip = widget.chips.keys.firstOrNull ?? '';
  final _picked = <String, int>{};
  late String _sort = widget.sorts.keys.firstOrNull ?? '';
  String _q = '';
  RangeValues _budget = CampaignBudgetFilter.any;

  late final _pages = Pages<T>((search) => widget.load(search), _ask);
  Loader<AdminPage<T>>? _loader;

  /// A chip and a filter that exclude each other, like "Brands" and "Creators".
  bool _nothing = false;

  Map<String, Object> _ask() {
    final ask = <String, Object>{};
    _nothing = false;
    for (final name in [
      _sort,
      _chip,
      for (final MapEntry(:key, :value) in widget.filters.entries)
        value[_picked[key] ?? 0].name,
    ]) {
      for (final MapEntry(:key, :value)
          in (widget.asks[name] ?? const <String, Object>{}).entries) {
        if (key != 'sort' && (ask[key] ?? value) != value) _nothing = true;
        ask[key] = value;
      }
    }
    if (_q.trim().isNotEmpty) ask['search'] = _q.trim();
    if (widget.campaignBudget != null) {
      if (_budget.start > 0) ask['min_budget'] = _budget.start.round();
      if (_budget.end.isFinite) ask['max_budget'] = _budget.end.round();
    }
    return ask;
  }

  void _change(VoidCallback change, {bool typing = false}) {
    setState(change);
    if (_loader case final loader?) _pages.look(loader.load, typing: typing);
  }

  Future<void> _next() async {
    final done = await _pages.next();
    if (!done && mounted) toast(context, 'That didn’t load. Try again.');
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  List<T> _pick(List<T> all, Map<String, int> picked) {
    var list = all
        .where(widget.chips[_chip] ?? (_) => true)
        .where(
          (x) =>
              widget.text == null ||
              widget.text!(x).toLowerCase().contains(_q.toLowerCase()),
        )
        .toList();
    if (widget.sorts[_sort] case final order?) list.sort(order);
    for (final MapEntry(key: name, value: options) in widget.filters.entries) {
      final o = options[picked[name] ?? 0];
      if (o.test != null) list = list.where(o.test!).toList();
      if (o.order != null) list.sort(o.order);
    }
    final amount = widget.campaignBudget;
    if (amount != null) {
      list = list.where((item) {
        final value = amount(item);
        return value >= _budget.start && value <= _budget.end;
      }).toList();
    }
    return list;
  }

  Widget _order(BuildContext context, int n) => Row(
    children: [
      Expanded(
        child: KText(
          '$n ${n == 1 ? 'person' : 'people'}',
          m(14),
          color: context.k.muted,
        ),
      ),
      Tap(
        label: 'Sort by, $_sort',
        onTap: () => showSheet(
          context,
          'Sort by',
          (sheet) => RowsCard([
            for (final name in widget.sorts.keys)
              LinkRow(
                name,
                trailing: name == _sort
                    ? const KIcon(KIcons.check, size: 20)
                    : const SizedBox(),
                onTap: () {
                  Navigator.pop(sheet);
                  _change(() => _sort = name);
                },
              ),
          ]),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            spacing: 4,
            children: [
              KText(_sort, b(14)),
              const KIcon(KIcons.chevronRight, size: 18),
            ],
          ),
        ),
      ),
    ],
  );

  void _filter(AdminPage<T> all) {
    var budget = _budget;
    final amount = widget.campaignBudget;
    final highest = amount == null
        ? 0
        : all.sum(
            'highest',
            (all) => all.fold(0, (n, item) {
              final value = amount(item);
              return n > value ? n : value;
            }),
          );
    final picked = {..._picked};
    showSheet(
      context,
      'Filters',
      (sheet) => StatefulBuilder(
        builder: (sheet, set) => VStack(18, [
          for (final MapEntry(key: name, value: options)
              in widget.filters.entries) ...[
            KText(name, b(13), color: sheet.k.muted),
            ChipWrap(
              [for (final o in options) o.name],
              (x) => options[picked[name] ?? 0].name == x,
              (x) => set(
                () => picked[name] = options.indexWhere((o) => o.name == x),
              ),
            ),
          ],
          if (amount != null)
            CampaignBudgetFilter(budget, highest, (v) => set(() => budget = v)),
          Row(
            spacing: 10,
            children: [
              Expanded(
                child: Btn('Clear', () {
                  Navigator.pop(sheet);
                  _change(() {
                    _picked.clear();
                    _budget = CampaignBudgetFilter.any;
                  });
                }, kind: BtnKind.light),
              ),
              Expanded(
                child: Btn(widget.filterAction, () {
                  Navigator.pop(sheet);
                  _change(() {
                    _picked.addAll(picked);
                    _budget = budget;
                  });
                }),
              ),
            ],
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    return LoadPage<AdminPage<T>>(
      load: _pages.first,
      placeholder: AdminPage.whole(w.placeholder),
      builder: (context, all, loader) {
        _loader = loader;
        return ListenableBuilder(
          listenable: _pages,
          builder: (context, _) => _page(context, all, loader),
        );
      },
    );
  }

  Widget _page(
    BuildContext context,
    AdminPage<T> all,
    Loader<AdminPage<T>> loader,
  ) {
    final w = widget;
    final rows = _pages.rows(all);
    final ready = _pages.ready;
    // Until the API answers, those already here that fit are shown.
    final list = all.whole || !ready
        ? _pick(rows, _picked)
        : _nothing
        ? <T>[]
        : rows;
    final more = _pages.more && !_nothing ? _next : null;
    final shown = ValueKey('$_chip $_q $_sort $_picked $_budget');
    final hasFilters = w.filters.isNotEmpty || w.campaignBudget != null;
    final body = [
      if (w.header != null) ...w.header!(context, all),
      if (w.hint != null)
        SearchField(
          w.hint!,
          onChanged: (v) => _change(() => _q = v, typing: true),
          button: hasFilters ? KIcons.filter : null,
          onButton: hasFilters ? () => _filter(all) : null,
        ),
      if (w.chips.isNotEmpty)
        ChipRow(
          items: w.chips.keys.toList(),
          value: _chip,
          label: (s) => s,
          onChanged: (s) => _change(() => _chip = s),
        ),
      if (w.sorts.isNotEmpty && list.isNotEmpty)
        _order(context, all.whole || !ready ? list.length : all.total),
      if (_pages.failed)
        Center(
          child: SmallBtn(
            'That didn’t load. Try again',
            () => _change(() {}),
            kind: BtnKind.light,
          ),
        ),
      if (list.isEmpty && !ready) ...[
        if (!_pages.failed)
          Center(child: KText('Looking…', r(14), color: context.k.muted)),
      ] else if (list.isEmpty)
        NothingCard(w.what)
      else if (w.cards)
        MoreList(key: shown, onMore: more, [
          for (final x in list) w.row(context, x),
        ])
      else
        KCard([
          MoreList(key: shown, onMore: more, [
            for (final (i, x) in list.indexed)
              VStack(16, [
                if (w.group != null &&
                    (i == 0 || w.group!(list[i - 1]) != w.group!(x)))
                  KText(w.group!(x), b(12), color: context.k.muted),
                w.row(context, x),
              ]),
          ]),
        ]),
    ];
    if (w.wallet != null) {
      return MoneyPage(
        title: w.title,
        action: w.action,
        onRefresh: loader.load,
        wallet: w.wallet!(context, all),
        sheet: body,
      );
    }
    return KPage(
      title: w.title,
      action: w.action,
      onBack: () => goBack(context, '/a'),
      onRefresh: loader.load,
      footer: w.footer,
      children: body,
    );
  }
}

/// Loads a list and shows the one item an address points to.
class AdminOne<T> extends StatelessWidget {
  const AdminOne({
    super.key,
    required this.load,
    required this.placeholder,
    required this.find,
    required this.builder,
  });

  final Future<List<T>> Function() load;
  final T placeholder;
  final bool Function(T) find;
  final Widget Function(BuildContext, T, List<T>) builder;

  Future<(T?, List<T>)> _one() async {
    final all = await load();
    return (all.where(find).firstOrNull, all);
  }

  @override
  Widget build(BuildContext context) => LoadPage<(T?, List<T>)>(
    load: _one,
    placeholder: (placeholder, [placeholder]),
    builder: (context, v, _) {
      final x = v.$1;
      if (x != null) return builder(context, x, v.$2);
      return KPage(
        title: '',
        onBack: () => goBack(context, '/a'),
        children: [
          EmptyState(
            photos: const [Photos.coffee, Photos.funkyPhone, Photos.tote],
            title: 'Already gone',
            sub: 'Someone on the team removed this.',
            action: 'Go to overview',
            onAction: () => context.go('/a'),
          ),
        ],
      );
    },
  );
}

/// A sheet that asks for a short text before something is decided.
void askText(
  BuildContext context, {
  required String title,
  required String sub,
  required String label,
  required String hint,
  required String action,
  void Function(String)? onDone,
  void Function(String topic, String text)? onAnswer,
  List<String> topics = const [],
  bool quiet = true,
  bool needed = true,
  String value = '',
}) {
  var text = value;
  var topic = topics.firstOrNull;
  showSheet(
    context,
    title,
    (sheet) => StatefulBuilder(
      builder: (sheet, set) => VStack(18, [
        KText(sub, r(14), color: sheet.k.muted),
        if (topics.isNotEmpty)
          ChipWrap(topics, (x) => x == topic, (x) => set(() => topic = x)),
        Field(
          label,
          lines: 4,
          value: value,
          hint: hint,
          onChanged: (v) => set(() => text = v),
        ),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn(
                'Cancel',
                () => Navigator.pop(sheet),
                kind: BtnKind.light,
              ),
            ),
            Expanded(
              child: Btn(
                action,
                () {
                  Navigator.pop(sheet);
                  onDone?.call(text.trim());
                  onAnswer?.call(topic ?? '', text.trim());
                },
                kind: quiet ? BtnKind.danger : BtnKind.primary,
                enabled: !needed || text.trim().length > 2,
              ),
            ),
          ],
        ),
      ]),
    ),
  );
}

/// Asks who it is before money or keys change. Gives the code for the API,
/// which the design replaces by a passkey, or null when the person stopped.
Future<String?> confirmYou(BuildContext context) async => !isSample(context)
    ? askTwoStep(context)
    : await showSheet<bool>(
            context,
            null,
            (sheet) => VStack(18, [
              const Center(
                child: IconDot(
                  KIcons.lock,
                  size: 72,
                  iconSize: 30,
                  bg: Brand.green,
                  fg: Colors.black,
                ),
              ),
              KText('Confirm it’s you', h(24), align: TextAlign.center),
              KText(
                'Use your passkey to continue.',
                r(15),
                color: sheet.k.muted,
                align: TextAlign.center,
              ),
              Btn('Use passkey', () => Navigator.pop(sheet, true)),
            ]),
          ) ==
          true
    ? ''
    : null;

/// Heights from 0 to 1 for a chart.
List<double> barHeights(List<Bar> bars) {
  final top = bars.fold(0, (a, b) => b.$2 > a ? b.$2 : a);
  return [for (final (_, n) in bars) top == 0 ? 0 : n / top];
}

int part(int some, int all) => all == 0 ? 0 : (some * 100 / all).round();
