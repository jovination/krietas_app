import 'package:flutter/foundation.dart';

import '../../../../domain/models/models.dart';
import '../../../../domain/repositories/repositories.dart';

/// Files, link and note on their way to the brand.
class SubmitViewModel extends ChangeNotifier {
  SubmitViewModel(this._work, this.job) {
    if (job.status == JobStatus.review) {
      files = [...job.files];
      place = job.postedOn.isEmpty ? 'Instagram' : job.postedOn;
      link = job.link;
      note = job.note;
    } else if (job.status == JobStatus.revision) {
      files = [];
    }
  }

  final WorkRepository _work;
  final Job job;

  List<String> files = [];
  String place = 'Instagram';
  String link = '';
  String note = '';
  bool sending = false;

  void addFile(String reference) {
    files = [...files, reference];
    notifyListeners();
  }

  void remove(String f) {
    files = files.where((x) => x != f).toList();
    notifyListeners();
  }

  void setPlace(String v) {
    place = v;
    notifyListeners();
  }

  void setLink(String v) => link = v;
  void setNote(String v) => note = v;

  Future<void> send() async {
    if (sending) return;
    sending = true;
    notifyListeners();
    try {
      await _work.submit(
        job.campaign.id,
        files,
        note: note.trim(),
        postedOn: place,
        link: place == 'Not yet' ? '' : link.trim(),
      );
    } finally {
      sending = false;
      notifyListeners();
    }
  }
}
