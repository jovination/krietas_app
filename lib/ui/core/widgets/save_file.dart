import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/exports/export_service.dart';
import '../../../data/exports/pdf.dart';
import '../../../data/uploads/local_upload.dart';
import '../../../data/uploads/upload.dart';
import '../theme/icons.dart';
import 'overlays.dart';

const _pdf = 'application/pdf';

/// Saves a PDF where the person chooses. Says so only once it is written.
Future<void> savePdf(
  BuildContext context, {
  required String file,
  required String title,
  required String subtitle,
  required List<PdfRow> rows,
  String note = '',
  required String done,
}) => _run(
  context,
  () async =>
      writePdf(title: title, subtitle: subtitle, rows: rows, note: note),
  (service, bytes) => service.save(file, _pdf, bytes),
  done,
);

/// Opens the phone's share sheet, which is its own answer to the tap.
Future<void> sharePdf(
  BuildContext context, {
  required String file,
  required String title,
  required String subtitle,
  required List<PdfRow> rows,
}) => _run(
  context,
  () async => writePdf(title: title, subtitle: subtitle, rows: rows),
  (service, bytes) => service.share(file, _pdf, bytes),
  null,
);

/// Saves a copy of submitted work: a file kept on this phone or a sample photo.
Future<void> saveWork(BuildContext context, String ref) {
  final name = isLocalAttachment(ref)
      ? attachmentName(ref)
      : ref.split('/').last;
  return _run(
    context,
    () async => isLocalAttachment(ref)
        ? await readAttachment(ref)
        : (await rootBundle.load(ref)).buffer.asUint8List(),
    (service, bytes) => service.save(name, _typeOf(name), bytes),
    'Downloaded',
  );
}

String _typeOf(String name) => switch (name.split('.').last.toLowerCase()) {
  'png' => 'image/png',
  'jpg' || 'jpeg' => 'image/jpeg',
  'webp' => 'image/webp',
  'mp4' => 'video/mp4',
  'mov' => 'video/quicktime',
  'pdf' => _pdf,
  _ => 'application/octet-stream',
};

Future<void> _run(
  BuildContext context,
  Future<Uint8List> Function() make,
  Future<bool> Function(ExportService, Uint8List) send,
  String? done,
) async {
  final service = context.read<ExportService>();
  try {
    final sent = await send(service, await make());
    if (sent && done != null && context.mounted) {
      toast(context, done, icon: KIcons.download);
    }
  } on Object {
    if (context.mounted) {
      toast(context, 'Could not save the file. Try again.', icon: KIcons.x);
    }
  }
}
