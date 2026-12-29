import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../kit.dart';

/// What came out of [scanDocument].
sealed class Scan {
  const Scan();
}

/// The part of the picture inside the frame.
class ScanTaken extends Scan {
  const ScanTaken(this.photo);
  final PickedUpload photo;
}

class ScanFromPhone extends Scan {
  const ScanFromPhone();
}

/// Opens the camera with a frame to put a card or a paper in. Null when the
/// person closes it.
Future<Scan?> scanDocument(BuildContext context, {bool paper = false}) =>
    Navigator.of(context, rootNavigator: true).push<Scan>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ScannerView(paper: paper),
      ),
    );

class ScannerView extends StatefulWidget {
  const ScannerView({super.key, this.paper = false});

  final bool paper;

  @override
  State<ScannerView> createState() => _ScannerViewState();
}

enum _Camera { starting, ready, taking, denied, missing }

class _ScannerViewState extends State<ScannerView> with WidgetsBindingObserver {
  late bool _paper = widget.paper;
  var _camera = _Camera.starting;
  MethodChannel? _channel;

  /// The camera is let go while the app is away, and starts anew after.
  bool _away = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final away = switch (state) {
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => true,
      AppLifecycleState.inactive => _away,
      AppLifecycleState.resumed => false,
    };
    if (away == _away) return;
    _drop();
    setState(() {
      _away = away;
      _camera = _Camera.starting;
    });
  }

  void _drop() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _drop();
    super.dispose();
  }

  void _made(int id) {
    if (!mounted) return;
    _drop();
    final channel = _channel = MethodChannel('krietas/camera/$id');
    channel.setMethodCallHandler((call) async {
      if (!mounted || channel != _channel) return;
      setState(
        () => _camera = switch (call.method) {
          'ready' => _Camera.ready,
          'denied' => _Camera.denied,
          _ => _Camera.missing,
        },
      );
    });
    // Asks for the camera, and answers through the handler above.
    channel.invokeMethod<void>('start').ignore();
  }

  Future<void> _take(Rect frame, Size page) async {
    final channel = _channel;
    if (_camera != _Camera.ready || channel == null) return;
    Feel.light();
    setState(() => _camera = _Camera.taking);
    Uint8List? photo;
    try {
      photo = await channel.invokeMethod<Uint8List>('capture', [
        frame.left / page.width,
        frame.top / page.height,
        frame.width / page.width,
        frame.height / page.height,
      ]);
    } on PlatformException {
      photo = null;
    }
    if (!mounted || channel != _channel) return;
    if (photo == null || photo.isEmpty) {
      setState(() => _camera = _Camera.ready);
      toast(context, 'That didn’t work. Try again.');
      return;
    }
    final bytes = photo;
    Navigator.pop(
      context,
      ScanTaken(
        PickedUpload('document.jpg', bytes.length, () => Stream.value(bytes)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final off = _camera == _Camera.denied || _camera == _Camera.missing;
    return LightStatusBar(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, box) {
            final page = box.biggest;
            final top = topInset(context) + Room.round + 24;
            final bottom = page.height - bottomInset(context);
            // Phone button, shutter and switch, from the bottom up.
            final fromPhone = bottom - 48,
                shutter = fromPhone - 8 - 84,
                kind = shutter - 20 - 48;
            final room = Rect.fromLTRB(
              26,
              top + 72,
              page.width - 26,
              kind - 20,
            );
            final ratio = _paper ? 1 / 1.414 : 1.586;
            final width = max(
              80.0,
              min(min(room.width, 480.0), room.height * ratio),
            );
            final frame = Rect.fromCenter(
              center: room.center,
              width: width,
              height: width / ratio,
            );
            return Stack(
              children: [
                if (!_away && !off)
                  Positioned.fill(
                    child: ExcludeSemantics(child: _CameraView(_made)),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<Rect?>(
                      tween: RectTween(end: frame),
                      duration: Motion.of(context, Motion.move),
                      curve: Motion.smooth,
                      builder: (_, rect, _) =>
                          CustomPaint(painter: _FramePainter(rect!)),
                    ),
                  ),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  top: top,
                  child: VStack(8, [
                    Semantics(
                      header: true,
                      child: KText(
                        _paper
                            ? 'Fit your document in the frame'
                            : 'Fit your card in the frame',
                        m(20),
                        color: Colors.white,
                        align: TextAlign.center,
                        max: 1,
                      ),
                    ),
                    KText(
                      'Good light, no glare. All four corners showing.',
                      r(14),
                      color: Colors.white70,
                      align: TextAlign.center,
                      max: 1,
                    ),
                  ]),
                ),
                if (off)
                  Positioned.fromRect(
                    rect: frame,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: Semantics(
                          liveRegion: true,
                          child: KText(
                            _camera == _Camera.denied
                                ? 'Krietas can’t use your camera. Allow it in your phone’s settings.'
                                : 'The camera isn’t available. Choose a photo from your phone.',
                            r(16),
                            color: Colors.white,
                            align: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: kind,
                  child: Center(
                    child: _Kinds(_paper, (v) => setState(() => _paper = v)),
                  ),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: shutter,
                  child: Center(
                    child: _Shutter(
                      busy: _camera == _Camera.taking,
                      onTap: _camera == _Camera.ready
                          ? () => _take(frame, page)
                          : null,
                    ),
                  ),
                ),
                Positioned(
                  left: 60,
                  right: 60,
                  top: fromPhone,
                  height: 48,
                  child: Tap(
                    label: 'Choose from phone',
                    onTap: () => Navigator.pop(context, const ScanFromPhone()),
                    child: Center(
                      child: ExcludeSemantics(
                        child: KText(
                          'Choose from phone',
                          m(16),
                          color: Colors.white,
                          max: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 20,
                  top: topInset(context),
                  child: RoundBtn(
                    KIcons.x,
                    () => Navigator.pop(context),
                    label: 'Close',
                    onPhoto: true,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _FramePainter extends CustomPainter {
  const _FramePainter(this.frame);
  final Rect frame;

  @override
  void paint(Canvas canvas, Size size) {
    final hole = RRect.fromRectAndRadius(frame, const Radius.circular(28));
    canvas
      ..drawDRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.zero),
        hole,
        Paint()..color = const Color(0xB3000000),
      )
      ..drawRRect(
        hole,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Brand.green,
      );
  }

  @override
  bool shouldRepaint(_FramePainter old) => old.frame != frame;
}

/// A card lies flat, a slip or a certificate stands.
class _Kinds extends StatelessWidget {
  const _Kinds(this.paper, this.onChanged);
  final bool paper;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0x40FFFFFF),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (name, value) in const [('Card', false), ('Paper', true)])
          Tap(
            label: name,
            selected: paper == value,
            onTap: () => onChanged(value),
            child: Container(
              width: 88,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: paper == value ? Colors.white : null,
                borderRadius: BorderRadius.circular(20),
              ),
              child: ExcludeSemantics(
                child: KText(
                  name,
                  m(16),
                  max: 1,
                  color: paper == value ? Colors.black : Colors.white,
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Shutter extends StatelessWidget {
  const _Shutter({required this.busy, required this.onTap});
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: 'Take photo',
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null && !busy ? .4 : 1,
      child: Container(
        width: 84,
        height: 84,
        padding: const EdgeInsets.all(8),
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            color: Brand.green,
            shape: BoxShape.circle,
          ),
          child: busy ? const Center(child: Spinner(size: 28)) : null,
        ),
      ),
    ),
  );
}

/// The phone's own camera, made in AppDelegate.swift and CameraView.kt.
class _CameraView extends StatelessWidget {
  const _CameraView(this.onMade);
  final ValueChanged<int> onMade;

  static const _type = 'krietas/camera';

  @override
  Widget build(BuildContext context) => switch (defaultTargetPlatform) {
    TargetPlatform.iOS => UiKitView(
      viewType: _type,
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      onPlatformViewCreated: onMade,
    ),
    TargetPlatform.android => AndroidView(
      viewType: _type,
      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
      onPlatformViewCreated: onMade,
    ),
    _ => const SizedBox.shrink(),
  };
}
