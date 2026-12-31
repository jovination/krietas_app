import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';

/// Finds people by name. The ones already on the phone show at once, and the
/// API adds the others a moment after the last letter.
class PeopleSearch extends ChangeNotifier {
  PeopleSearch(this._feed);

  static const wait = Duration(milliseconds: 300);

  /// The most the API sends for one name.
  static const most = 50;

  final FeedRepository _feed;
  final _met = <String, Person>{};
  Timer? _soon;
  String _name = '';
  bool _gone = false;

  void look(String name) {
    _name = name.trim();
    _soon?.cancel();
    if (_name.isNotEmpty) _soon = Timer(wait, _ask);
  }

  Future<void> _ask() async {
    try {
      final found = await _feed.people(_name);
      if (_gone) return;
      _met.addAll({for (final p in found) p.id: p});
      notifyListeners();
    } on Exception {
      // The people already here still show.
    }
  }

  /// Everyone called [name], first the ones in [known].
  List<Person> matches(Iterable<Person> known, String name) {
    final q = name.trim().toLowerCase();
    final all = {
      for (final p in known) p.id: p,
      // Only for a name: these are answers to earlier questions.
      if (q.isNotEmpty)
        for (final p in _met.values) p.id: p,
    };
    return [
      for (final p in all.values)
        if ('${p.name} ${p.handle}'.toLowerCase().contains(q)) p,
    ];
  }

  @override
  void dispose() {
    _gone = true;
    _soon?.cancel();
    super.dispose();
  }
}
