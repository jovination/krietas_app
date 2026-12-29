import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/kit.dart';

/// Select an existing gallery asset or import a file into private device storage.
Future<String?> choosePhoto(
  BuildContext context, {
  String title = 'Choose a photo',
  FileUse use = FileUse.image,
  String done = 'Done',
}) async {
  if (!isSample(context)) return chooseAttachment(context, use, done: done);
  const device = 'pick-from-device';
  final choice = await showSheet<String>(
    context,
    title,
    (sheet) => VStack(16, [
      Btn('Choose from device', () => Navigator.pop(sheet, device)),
      KText('Sample photos', b(14)),
      GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        padding: EdgeInsets.zero,
        children: [
          for (final (i, p) in const [
            Photos.jovination,
            Photos.limeCase,
            Photos.goldenHour,
            Photos.funkyPhone,
            Photos.reach,
            Photos.skincare,
            Photos.coffee,
            Photos.friends,
            Photos.laptop,
          ].indexed)
            Tap(
              label: 'Photo ${i + 1}',
              onTap: () => Navigator.pop(sheet, p),
              child: Photo(p, radius: 24),
            ),
        ],
      ),
    ]),
  );
  if (choice != device) return choice;
  if (!context.mounted) return null;
  return chooseAttachment(context, use, done: done);
}

const cities = [
  'Dar es Salaam, Tanzania',
  'Arusha, Tanzania',
  'Mwanza, Tanzania',
  'Dodoma, Tanzania',
  'Zanzibar, Tanzania',
  'Mbeya, Tanzania',
  'Nairobi, Kenya',
  'Kampala, Uganda',
];

Future<String?> pickLocation(BuildContext context, String current) =>
    showSheet<String>(context, 'Pick a location', (sheet) {
      var q = '';
      return StatefulBuilder(
        builder: (sheet, set) {
          final found = cities
              .where((c) => c.toLowerCase().contains(q.toLowerCase()))
              .toList();
          return VStack(18, [
            SearchField('Search a city', onChanged: (v) => set(() => q = v)),
            if (found.isEmpty)
              KText('No city matches “$q”.', r(14), color: sheet.k.muted)
            else
              KCard([
                for (final (i, c) in found.indexed) ...[
                  if (i > 0) const HairLine(),
                  Tap(
                    label: c,
                    selected: c == current,
                    onTap: () => Navigator.pop(sheet, c),
                    child: SizedBox(
                      height: 36,
                      child: Row(
                        children: [
                          Expanded(child: KText(c, m(16))),
                          RadioDot(c == current),
                        ],
                      ),
                    ),
                  ),
                ],
              ]),
          ]);
        },
      );
    });

/// Writes a NIDA number as 19851213-12345-00001-12 while typing.
class NidaFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue now,
  ) {
    final d = now.text.replaceAll(RegExp(r'\D'), '');
    final out = StringBuffer();
    for (var i = 0; i < d.length && i < 20; i++) {
      if (i == 8 || i == 13 || i == 18) out.write('-');
      out.write(d[i]);
    }
    return TextEditingValue(
      text: '$out',
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

/// Upload box that turns into a file row once a document is chosen.
class DocumentField extends StatelessWidget {
  const DocumentField({
    super.key,
    required this.label,
    required this.file,
    required this.onChanged,
    this.card = false,
  });

  final String label;
  final String? file;
  final ValueChanged<String?> onChanged;

  /// An ID card, and not a paper.
  final bool card;

  static const _max = 10000000;

  Future<void> _scan(BuildContext context) async {
    final scan = await scanDocument(context, paper: !card);
    if (!context.mounted) return;
    switch (scan) {
      case ScanTaken(:final photo):
        final kept = await keepUpload(context, photo, maxBytes: _max);
        if (context.mounted && kept != null) onChanged(kept);
      case ScanFromPhone():
        await _choose(context);
      case null:
    }
  }

  Future<void> _choose(BuildContext context) async {
    final selected = await chooseAttachment(
      context,
      FileUse.document,
      maxBytes: _max,
    );
    if (context.mounted && selected != null) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => VStack(8, [
    KText(label, b(14)),
    if (file == null) ...[
      UploadBox(
        card ? 'Scan your card' : 'Scan your document',
        'With your camera',
        height: 130,
        () => _scan(context),
      ),
      SmallBtn('Choose a file', () => _choose(context), kind: BtnKind.light),
      KText('PNG, JPG, PDF or Word · max 10MB', r(13), color: context.k.muted),
    ] else
      KCard(padding: const EdgeInsets.all(16), radius: 28, [
        LinkRow(
          shortFile(file!),
          sub: 'Ready to send',
          icon: KIcons.document,
          trailing: RoundBtn(
            KIcons.x,
            () => onChanged(null),
            label: 'Remove file',
            iconSize: 18,
            size: 44,
          ),
        ),
      ]),
  ]);
}
