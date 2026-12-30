import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';

/// The profile picture of a creator or the logo of a brand. Null when there
/// is none, then the page keeps its usual photo.
class OwnPicture extends StatefulWidget {
  const OwnPicture(this.role, this.builder, {super.key});

  final Role role;
  final Widget Function(String? own) builder;

  @override
  State<OwnPicture> createState() => _OwnPictureState();
}

class _OwnPictureState extends State<OwnPicture> {
  /// Empty while nobody knows yet, so no other face shows in the meantime.
  late String? _photo = _known() ?? '';

  /// What the app already has, so nothing changes in front of the user.
  String? _known() {
    try {
      return _use(context.read<ProfileRepository>().ownerProfile(widget.role));
    } catch (_) {
      return null;
    }
  }

  static String? _use(Person p) => p.photo.isEmpty ? null : p.photo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Takes over a picture that was changed while this stayed on the page.
  @override
  void didUpdateWidget(OwnPicture old) {
    super.didUpdateWidget(old);
    _photo = _known() ?? _photo;
  }

  Future<void> _load() async {
    try {
      final me = await context.read<ProfileRepository>().me(widget.role);
      if (mounted) setState(() => _photo = _use(me));
    } on Exception {
      if (mounted && _photo == '') setState(() => _photo = null);
    }
  }

  @override
  Widget build(BuildContext context) => widget.builder(_photo);
}
