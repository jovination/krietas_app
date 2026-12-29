import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';
import '../../../../domain/use_cases/fees.dart';

/// A proposal while it is being written.
class ApplyViewModel extends ChangeNotifier {
  ApplyViewModel(
    this._work,
    this.campaign,
    this.choices, {
    this.past = const {},
  }) : price = _middle(campaign.min, campaign.max);

  final WorkRepository _work;
  final Campaign campaign;
  int price;
  String idea = '';

  /// Work that can be added: photo, name and what the API knows it by.
  final List<(String, String, String)> choices;
  Set<String> past;
  bool sending = false;

  static int _middle(int a, int b) => ((a + (b - a) * .625) ~/ 10000) * 10000;

  CreatorSplit get split => CreatorSplit(price);
  bool get ideaReady => idea.trim().length >= 10;

  void setPrice(double v) {
    price = v.round();
    notifyListeners();
  }

  void setIdea(String v) {
    idea = v;
    notifyListeners();
  }

  void togglePast(String name) {
    past = past.contains(name) ? ({...past}..remove(name)) : {...past, name};
    notifyListeners();
  }

  Future<void> send() async {
    sending = true;
    notifyListeners();
    try {
      await _work.apply(campaign, price, idea.trim(), pastWork: past.toList());
    } finally {
      sending = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
