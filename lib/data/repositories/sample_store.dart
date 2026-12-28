import 'dart:async';

import '../uploads/attachment_store.dart';
import 'attachment_records.dart';

import '../../domain/repositories/repositories.dart';

/// Shared by the sample repositories: a pretend network delay and a signal
/// after every change.
abstract class SampleStore implements DataChanges {
  SampleStore(this.delay, [this.attachmentStore]);
  final AttachmentStore? attachmentStore;
  RecordMap attachmentRecords() => {};
  // Once a record has owned a file, retain subsequent edits even if its last
  // file is removed. Otherwise a cold start resurrects the sample defaults.
  final _owners = <(String, String)>{};
  bool keepOwner(String group, String id, bool ownsFile) {
    if (ownsFile) _owners.add((group, id));
    return _owners.contains((group, id));
  }

  void restoreAttachments(RecordMap state) {
    for (final entry in state.entries) {
      if (entry.value is Map) {
        _owners.add((entry.key, 'owner'));
      } else {
        for (final row in records(state, entry.key)) {
          final id = switch (entry.key) {
            'checks' => row['userId'] as String,
            'threads' => "${row['role']}/${row['id']}",
            _ => row['id'] as String,
          };
          _owners.add((entry.key, id));
        }
      }
    }
  }

  final Duration delay;
  final _changed = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => _changed.stream;

  Future<T> after<T>(T Function() value) => delay == Duration.zero
      ? Future.sync(value)
      : Future.delayed(delay, value);

  void changed() {
    attachmentStore?.write(attachmentRecords());
    _changed.add(null);
  }

  Future<T> change<T>(T Function() f) => after(() {
    final v = f();
    changed();
    return v;
  });
}
