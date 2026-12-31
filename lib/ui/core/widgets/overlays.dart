import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../answers.dart';
import '../feel.dart';
import '../motion.dart';
import '../theme/icons.dart';
import '../theme/palette.dart';
import '../theme/type.dart';
import 'basics.dart';
import 'controls.dart';
import 'pages.dart';
import 'sheet.dart';

/// Opens a bottom sheet with the design's grip, corners and spacing.
Future<T?> showSheet<T>(
  BuildContext context,
  String? title,
  WidgetBuilder body, {
  bool animateSize = true,
}) => Navigator.of(context, rootNavigator: true).push(
  SheetRoute<T>(
    (context) => KSheet(
      title: title,
      animateSize: animateSize,
      child: Builder(builder: body),
    ),
  ),
);

/// Asks before something that cannot be undone. Returns true when confirmed.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String sub,
  required String action,
  String cancel = 'Cancel',
  bool quiet = false,
}) async =>
    await showSheet<bool>(
      context,
      title,
      (context) => VStack(18, [
        KText(sub, r(14), color: context.k.muted),
        Row(
          spacing: 10,
          children: [
            Expanded(
              child: Btn(
                cancel,
                () => Navigator.pop(context, false),
                kind: BtnKind.light,
              ),
            ),
            Expanded(
              child: Btn(
                action,
                () => Navigator.pop(context, true),
                kind: quiet ? BtnKind.danger : BtnKind.primary,
              ),
            ),
          ],
        ),
      ]),
    ) ??
    false;

/// Asks first, then deletes a draft. Returns true when it is gone.
Future<bool> deleteDraft(
  BuildContext context, {
  required String title,
  required Future<void> Function() delete,
}) async {
  final name = title.trim();
  final yes = await confirm(
    context,
    title: 'Delete this draft?',
    sub: name.isEmpty
        ? 'You can’t get it back.'
        : '“${name.length > 40 ? '${name.substring(0, 40).trim()}…' : name}” can’t be brought back.',
    action: 'Delete',
    quiet: true,
  );
  if (!yes || !await worked(delete())) return false;
  if (context.mounted) toast(context, 'Draft deleted', icon: KIcons.trash2);
  return true;
}

/// Closing a campaign that is being written: keep it or delete it.
/// A tap outside the sheet goes back to writing.
Future<void> leaveDraft(
  BuildContext context, {
  required String title,
  required VoidCallback onSave,
  required Future<void> Function() delete,
  required VoidCallback onDeleted,
}) => showSheet(
  context,
  'Leave this draft?',
  (sheet) => VStack(18, [
    KText('Saved drafts wait in My campaigns.', r(16)),
    Row(
      spacing: 10,
      children: [
        Expanded(
          child: Btn('Delete draft', () async {
            Navigator.pop(sheet);
            final gone = await deleteDraft(
              context,
              title: title,
              delete: delete,
            );
            if (gone && context.mounted) onDeleted();
          }, kind: BtnKind.danger),
        ),
        Expanded(
          child: Btn('Save and leave', () {
            Navigator.pop(sheet);
            onSave();
          }, kind: BtnKind.dark),
        ),
      ],
    ),
  ]),
);

/// Success sheet with a big green check.
Future<void> showDone(
  BuildContext context, {
  required String title,
  required String sub,
  required String action,
  VoidCallback? onAction,
  String done = 'Done',
}) => showSheet(
  context,
  null,
  (context) => VStack(16, [
    const Center(
      child: Burst(
        child: Pop(
          child: IconDot(
            KIcons.check,
            size: 64,
            iconSize: 28,
            bg: Brand.green,
            fg: Colors.black,
          ),
        ),
      ),
    ),
    KText(title, h(24), align: TextAlign.center),
    KText(sub, r(14), color: context.k.muted, align: TextAlign.center),
    Btn(action, () {
      Navigator.pop(context);
      onAction?.call();
    }),
    if (onAction != null)
      Btn(done, () => Navigator.pop(context), kind: BtnKind.light),
  ]),
);

OverlayEntry? _toast;

/// Short glass message at the top, such as "Link copied". It drops in, leaves
/// by itself and can be flicked away.
void toast(BuildContext context, String text, {KIcons icon = KIcons.check}) =>
    toastOn(Overlay.of(context, rootOverlay: true), text, icon: icon);

void toastOn(OverlayState overlay, String text, {KIcons icon = KIcons.check}) {
  icon == KIcons.help ? Feel.bad() : Feel.light();
  _toast?.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(text, icon, () {
      if (_toast != entry) return;
      entry.remove();
      _toast = null;
    }),
  );
  _toast = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast(this.text, this.icon, this.onGone);

  final String text;
  final KIcons icon;
  final VoidCallback onGone;

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _c.animateWith(SpringSimulation(Motion.spring(.5, .22), 0, 1, 0));
    _timer = Timer(const Duration(milliseconds: 2200), _leave);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _c.dispose();
    super.dispose();
  }

  Future<void> _leave() async {
    _timer?.cancel();
    await _c.animateTo(
      0,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeIn,
    );
    if (mounted) widget.onGone();
  }

  @override
  Widget build(BuildContext context) => Positioned(
    top: topInset(context),
    left: 20,
    right: 20,
    child: Center(
      child: GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < 0) _leave();
        },
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) => Opacity(
            opacity: _c.value.clamp(0, 1),
            child: Motion.still(context)
                ? child
                : Transform.translate(
                    offset: Offset(0, -70 * (1 - _c.value)),
                    child: Transform.scale(
                      scale: .85 + .15 * _c.value,
                      child: child,
                    ),
                  ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: Semantics(
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
                // The line keeps it visible on a dark page.
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(40),
                  border: Border.all(color: const Color(0x24FFFFFF)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 10,
                  children: [
                    IconDot(
                      widget.icon,
                      size: 32,
                      iconSize: 16,
                      bg: Brand.green,
                      fg: Colors.black,
                    ),
                    Flexible(
                      child: KText(widget.text, b(15), color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A sheet with one list to choose from. Returns the choice.
Future<T?> pickOne<T>(
  BuildContext context,
  String title,
  List<T> items,
  String Function(T) label,
  T? current, {
  Color? unselectedRadioBorder,
}) => showSheet<T>(
  context,
  title,
  (context) => KCard([
    for (final (i, x) in items.indexed) ...[
      if (i > 0) const HairLine(),
      Tap(
        label: label(x),
        selected: x == current,
        onTap: () => Navigator.pop(context, x),
        child: SizedBox(
          height: 44,
          child: Row(
            children: [
              Expanded(child: KText(label(x), m(16))),
              RadioDot(x == current, offBorder: unselectedRadioBorder),
            ],
          ),
        ),
      ),
    ],
  ]),
);

/// A sheet of actions, such as "Post options".
Future<void> showActions(
  BuildContext context,
  String title,
  List<(KIcons, String, String?, VoidCallback)> actions,
) => showSheet(
  context,
  title.isEmpty ? null : title,
  (context) => RowsCard(gap: 14, [
    for (final (icon, name, sub, run) in actions)
      LinkRow(
        name,
        sub: sub,
        icon: icon,
        onTap: () {
          Navigator.pop(context);
          run();
        },
      ),
  ]),
);

void copyText(BuildContext context, String text, String message) {
  Clipboard.setData(ClipboardData(text: text));
  toast(context, message, icon: KIcons.link);
}
