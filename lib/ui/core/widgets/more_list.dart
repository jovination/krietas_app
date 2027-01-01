import 'package:material_ui/material_ui.dart';

import '../kit.dart';

/// A list that always has an end. A long one shows its first part, and a
/// button adds the next. Nothing loads by itself while scrolling.
class MoreList extends StatefulWidget {
  const MoreList(
    this.children, {
    super.key,
    this.gap = 16,
    this.edge = 0,
    this.onMore,
  });

  static const step = 10;

  final List<Widget> children;
  final double gap;

  /// Space around "Show more", for rows that bring their own.
  final double edge;

  /// Brings the next ones. Null when [children] is everything.
  final Future<void> Function()? onMore;

  @override
  State<MoreList> createState() => _MoreListState();
}

class _MoreListState extends State<MoreList> {
  int _shown = MoreList.step;
  bool _busy = false;

  Future<void> _more() async {
    setState(() => _shown += MoreList.step);
    if (widget.children.length >= _shown || widget.onMore == null) return;
    setState(() => _busy = true);
    await widget.onMore!();
    if (mounted) setState(() => _busy = false);
  }

  // Its own group for screen readers. Without it Flutter loses track of the
  // items when they change while another page covers the list.
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: VStack(widget.gap, [
      ...widget.children.take(_shown),
      if (!_busy && (widget.children.length > _shown || widget.onMore != null))
        Padding(
          padding: EdgeInsets.symmetric(vertical: widget.edge),
          child: Center(
            child: SmallBtn('Show more', _more, kind: BtnKind.light),
          ),
        ),
    ]),
  );
}
