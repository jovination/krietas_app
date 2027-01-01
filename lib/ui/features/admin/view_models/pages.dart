import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../domain/models/admin_page.dart';

/// Keeps a long list and the words above it together: the first page comes
/// again when the words change, and the next pages when they are asked for.
class Pages<T> extends ChangeNotifier {
  Pages(this._load, this._wanted);

  /// Time for the next letter.
  static const wait = Duration(milliseconds: 300);

  final Future<List<T>> Function(AdminSearch) _load;
  final Map<String, Object> Function() _wanted;

  Map<String, Object> _ask = const {};
  List<T> _later = const [];
  int _page = 1;
  bool _more = false, _whole = true, _failed = false, _gone = false;
  Timer? _soon;

  /// The rows here are the answer to what is asked now.
  bool get ready => _whole || mapEquals(_ask, _wanted());

  /// The last question got no answer.
  bool get failed => _failed && !ready;
  bool get more => ready && _more;

  List<T> rows(AdminPage<T> first) => [...first, ..._later];

  Future<AdminPage<T>> first() async {
    while (true) {
      final ask = _wanted();
      final found = await _load((ask: ask, page: 1));
      final page = found is AdminPage<T> ? found : AdminPage.whole(found);
      if (!_gone && !page.whole && !mapEquals(ask, _wanted())) continue;
      _ask = ask;
      _later = const [];
      _page = 1;
      _more = page.more;
      _whole = page.whole;
      _failed = false;
      return page;
    }
  }

  /// The words changed. [again] loads the first page.
  void look(Future<void> Function() again, {bool typing = false}) {
    _soon?.cancel();
    _failed = false;
    if (_whole) return;
    _soon = Timer(typing ? wait : Duration.zero, () async {
      await again();
      if (_gone || ready) return;
      _failed = true;
      notifyListeners();
    });
  }

  /// Adds the next page. False when it did not come.
  Future<bool> next() async {
    final ask = _ask;
    try {
      final page = await _load((ask: ask, page: _page + 1));
      // The list may have started again in the meantime.
      if (_gone || !identical(ask, _ask)) return true;
      _page++;
      _later = [..._later, ...page];
      _more = page is AdminPage<T> && page.more;
      notifyListeners();
      return true;
    } on Exception {
      return false;
    }
  }

  @override
  void dispose() {
    _gone = true;
    _soon?.cancel();
    super.dispose();
  }
}
