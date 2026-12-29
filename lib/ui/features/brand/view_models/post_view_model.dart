import 'package:flutter/foundation.dart';

import '../../../../domain/models/brand.dart';
import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/brand_repository.dart';
import '../../../../domain/use_cases/format.dart';

/// A campaign while the brand writes it.
class PostViewModel extends ChangeNotifier {
  PostViewModel(
    this._repo,
    this.brand, {
    BrandCampaign? from,
    this.again = false,
  }) : _from = from {
    final c = from?.campaign;
    if (c == null) return;
    title = c.title;
    photo = c.photo;
    category = c.category;
    brief = c.brief;
    min = c.min;
    max = c.max;
    places = from!.places;
    platforms = c.platforms.toSet();
    if (!again) day = parseLongDay(c.deadline) ?? day;
    final threshold = int.tryParse(c.minFollowers.replaceAll(',', ''));
    final stop = steps.indexOf(threshold ?? 0);
    if (stop >= 0) followers = stop;
    needs = [...c.needs];
    content = c.contentTypes.toSet();
  }

  static const steps = [
    1000,
    5000,
    10000,
    25000,
    50000,
    100000,
    250000,
    500000,
    1000000,
  ];

  final BrandRepository _repo;
  final Person brand;
  final BrandCampaign? _from;

  /// Posting an old campaign once more makes a new one.
  final bool again;

  String title = '', photo = '', category = 'Food', brief = '';
  int min = 200000, max = 600000, places = 3, followers = 2;
  DateTime day = DateTime.now().add(const Duration(days: 16));
  Set<Platform> platforms = {Platform.instagram, Platform.tiktok};
  Set<String> content = {'Video'};
  List<String> needs = [
    'Film in Swahili',
    'Show the product in the first 5 seconds',
  ];
  bool busy = false;

  int get minFollowers => steps[followers];
  int get daysLeft => day.difference(DateTime.now()).inDays + 1;

  void change(VoidCallback f) {
    f();
    notifyListeners();
  }

  /// Whether My campaigns already holds this draft.
  late bool saved = _from != null && !again;

  /// One id for all tries, so a second tap doesn't post it twice.
  late final String _id = _from == null || again
      ? 'c${DateTime.now().millisecondsSinceEpoch}'
      : _from.id;

  Campaign get campaign => Campaign(
    id: _id,
    title: title.trim().isEmpty ? 'New campaign' : title.trim(),
    brand: brand,
    photo: photo,
    min: min,
    max: max,
    closes: shortDay(day),
    deadline: longDay(day),
    category: category,
    platforms: platforms.toList(),
    creators: places,
    brief: brief.trim(),
    needs: needs,
    contentTypes: content.toList(),
    minFollowers: groupDigits(minFollowers),
    followers: '${groupDigits(minFollowers)}+ followers',
  );

  Future<void> save({required bool draft}) async {
    change(() => busy = true);
    final c = campaign;
    try {
      await _repo.saveCampaign(
        BrandCampaign(
          id: c.id,
          campaign: c,
          places: places,
          daysLeft: daysLeft,
          stage: draft ? CampaignStage.draft : CampaignStage.review,
          note: draft ? 'Not posted' : 'Sent today',
        ),
      );
      saved = true;
    } finally {
      change(() => busy = false);
    }
  }

  /// Forgets what was written, also in My campaigns.
  Future<void> delete() async {
    if (saved) await _repo.deleteCampaign(_id);
  }
}
