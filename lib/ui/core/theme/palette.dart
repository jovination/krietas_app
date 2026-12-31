import 'package:material_ui/material_ui.dart';

/// Every colour in the app. The names match the "Theme" variables in Figma,
/// so a change there maps to one line here.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.page,
    required this.pageWhite,
    required this.sheet,
    required this.card,
    required this.soft,
    required this.quiet,
    required this.quietStrong,
    required this.ink,
    required this.inkFill,
    required this.onInk,
    required this.onInkSoft,
    required this.accentOnInk,
    required this.muted,
    required this.line,
    required this.lineStrong,
    required this.tint,
    required this.tintStrong,
    required this.tintText,
    required this.amber,
    required this.amberText,
    required this.info,
    required this.infoText,
    required this.glass,
    required this.glassLine,
    required this.glassBar,
    required this.glow,
    required this.deep,
  });

  final Color page, pageWhite, sheet, card, soft, quiet, quietStrong;
  final Color ink, inkFill, onInk, onInkSoft, accentOnInk, muted;
  final Color line, lineStrong, tint, tintStrong, tintText;
  final Color amber, amberText, info, infoText;
  final Color glass, glassLine, glassBar, glow, deep;

  static const light = Palette(
    page: Color(0xFFF3F1F1),
    pageWhite: Color(0xFFFFFFFF),
    sheet: Color(0xFFF3F1F1),
    card: Color(0xFFFFFFFF),
    soft: Color(0xFFF3F1F1),
    quiet: Color(0xFFE4E4E4),
    quietStrong: Color(0xFFDCDCDC),
    ink: Color(0xFF000000),
    inkFill: Color(0xFF000000),
    onInk: Color(0xFFFFFFFF),
    onInkSoft: Color(0xA6FFFFFF),
    accentOnInk: Brand.green,
    muted: Color(0xFF6B5858),
    line: Color(0xFFDDDDDD),
    lineStrong: Color(0xFFA8A4A4),
    tint: Color(0xFFEEFFE5),
    tintStrong: Color(0xFFC9FBB0),
    tintText: Color(0xFF174504),
    amber: Color(0xFFFFF3D6),
    amberText: Color(0xFF8A5A00),
    info: Color(0xFFE6F0FF),
    infoText: Color(0xFF1B4FA8),
    glass: Color(0x99FFFFFF),
    glassLine: Color(0x12000000),
    glassBar: Color(0x73FFFFFF),
    glow: Brand.green,
    deep: Color(0xFF000000),
  );

  static const dark = Palette(
    page: Color(0xFF0C0C0D),
    pageWhite: Color(0xFF0C0C0D),
    sheet: Color(0xFF161618),
    card: Color(0xFF1E1E21),
    soft: Color(0xFF2C2C30),
    quiet: Color(0xFF2C2C30),
    quietStrong: Color(0xFF38383C),
    ink: Color(0xFFFFFFFF),
    inkFill: Color(0xFFFFFFFF),
    onInk: Color(0xFF000000),
    onInkSoft: Color(0x99000000),
    accentOnInk: Color(0xFF2F7D15),
    muted: Color(0xFFA8A2A4),
    line: Color(0xFF333338),
    lineStrong: Color(0xFF5A5A60),
    tint: Color(0xFF16290D),
    tintStrong: Color(0xFF234113),
    tintText: Color(0xFFC4F7AB),
    amber: Color(0xFF3A2B06),
    amberText: Color(0xFFFFCF66),
    info: Color(0xFF12233F),
    infoText: Color(0xFFA9CBFF),
    glass: Color(0x993A3A3F),
    glassLine: Color(0x1AFFFFFF),
    glassBar: Color(0x992C2C30),
    glow: Color(0xFF2A5A14),
    deep: Color(0xFF1E1E21),
  );

  @override
  Palette copyWith() => this;

  /// The theme switches at once, so the nearest side is enough.
  @override
  Palette lerp(Palette? other, double t) => t < .5 ? this : other ?? this;
}

/// Colours that stay the same in light and dark.
abstract final class Brand {
  static const green = Color(0xFF8FF466);
  static const forest = Color(0xFF174504);
  static const leaf = Color(0xFF2F7D15);
  static const lightBar = Color(0xFFC9FBB0);
  static const scrim = Color(0x8C000000);
  // Glass, one recipe for each use, as in the design:
  // on green or dark pages, buttons on photos, labels on photos, and large
  // panels with text on photos. Light pages use [Palette.glass].
  static const glassOnDark = Color(0x38FFFFFF);
  static const glassOnPhoto = Color(0x52000000);
  static const glassPanel = Color(0x73000000);
  static const glassBar = Color(0x1AFFFFFF);
  static const glassBadge = Color(0x59000000);
  static const glassBadgeLine = Color(0x38FFFFFF);
  static const paperMuted = Color(0xFF6B5858);

  /// The dark green background behind every money page.
  static const money = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [forest, Color(0xFF050F01), Color(0xFF000000)],
    stops: [0, .62, 1],
  );
}

extension PaletteOf on BuildContext {
  /// Neutral track visible against dark surfaces and a white knob.
  Color? get darkTrack => Theme.brightnessOf(this) == Brightness.dark
      ? const Color(0xFF787478)
      : null;

  Palette get k => Theme.of(this).extension<Palette>()!;
}
