import 'dart:convert';
import 'dart:typed_data';

/// One printed row: words on the left, a value on the right.
typedef PdfRow = (String label, String value);

/// Writes a plain A4 document with the fonts every PDF reader already has, so
/// no package is needed for receipts and statements.
Uint8List writePdf({
  required String title,
  required String subtitle,
  required List<PdfRow> rows,
  String note = '',
}) {
  const perPage = 32;
  final pages = <List<PdfRow>>[
    for (var i = 0; i < rows.length; i += perPage)
      rows.sublist(i, i + perPage > rows.length ? rows.length : i + perPage),
  ];
  if (pages.isEmpty) pages.add(const []);

  final objects = <List<int>>[
    latin1.encode('<< /Type /Catalog /Pages 2 0 R >>'),
    latin1.encode(
      '<< /Type /Pages /Count ${pages.length} /Kids ['
      '${[for (var i = 0; i < pages.length; i++) '${5 + i * 2} 0 R'].join(' ')}'
      '] >>',
    ),
    for (final font in const ['Helvetica', 'Helvetica-Bold'])
      latin1.encode(
        '<< /Type /Font /Subtype /Type1 /BaseFont /$font '
        '/Encoding /WinAnsiEncoding >>',
      ),
  ];
  for (final (i, page) in pages.indexed) {
    final text = BytesBuilder();
    void write(String font, int size, num x, num y, String words) => text
      ..add(latin1.encode('BT /$font $size Tf $x $y Td ('))
      ..add(_escape(words))
      ..add(latin1.encode(') Tj ET\n'));
    write('F2', 20, 48, 780, 'Krietas');
    write('F2', 14, 48, 750, title);
    write('F1', 10, 48, 734, subtitle);
    var y = 704;
    for (final (label, value) in page) {
      write('F1', 10, 48, y, _fit(label, 62));
      write('F2', 10, 380, y, _fit(value, 32));
      y -= 19;
    }
    if (note.isNotEmpty && i == pages.length - 1) {
      write('F1', 9, 48, y - 10, _fit(note, 100));
    }
    write('F1', 9, 48, 40, 'Page ${i + 1} of ${pages.length}');
    final stream = text.takeBytes();
    objects
      ..add(
        latin1.encode(
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
          '/Contents ${6 + i * 2} 0 R >>',
        ),
      )
      ..add([
        ...latin1.encode('<< /Length ${stream.length} >>\nstream\n'),
        ...stream,
        ...latin1.encode('\nendstream'),
      ]);
  }

  final out = BytesBuilder()
    ..add(latin1.encode('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n'));
  final offsets = <int>[];
  for (final (i, object) in objects.indexed) {
    offsets.add(out.length);
    out
      ..add(latin1.encode('${i + 1} 0 obj\n'))
      ..add(object)
      ..add(latin1.encode('\nendobj\n'));
  }
  final start = out.length;
  out.add(
    latin1.encode(
      'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n'
      '${[for (final o in offsets) '${o.toString().padLeft(10, '0')} 00000 n \n'].join()}'
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$start\n%%EOF\n',
    ),
  );
  return out.takeBytes();
}

String _fit(String s, int max) =>
    s.length <= max ? s : '${s.substring(0, max - 1)}…';

/// The letters of the standard Windows set, with ( ) and \ made safe.
List<int> _escape(String s) {
  const special = {
    0x2019: 0x92, // ’
    0x2018: 0x91, // ‘
    0x201C: 0x93, // “
    0x201D: 0x94, // ”
    0x2013: 0x96, // –
    0x2014: 0x97, // —
    0x2026: 0x85, // …
    0x2022: 0x95, // •
    0x2212: 0x2D, // −
  };
  return [
    for (final rune in s.runes)
      if (rune == 0x28 || rune == 0x29 || rune == 0x5C) ...[
        0x5C,
        rune,
      ] else if (special[rune] case final code?)
        code
      else if ((rune >= 0x20 && rune < 0x7F) || (rune >= 0xA0 && rune <= 0xFF))
        rune
      else
        0x3F,
  ];
}
