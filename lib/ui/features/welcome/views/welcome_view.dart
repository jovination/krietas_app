import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/kit.dart';

enum _Slide {
  discover('Discover\nopportunities made\nfor you', Photos.goldenHour),
  brands(
    'Connect with brands\nthat fit your style',
    'assets/images/welcome_brands.webp',
  ),
  community(
    'Create together and\ngrow together',
    'assets/images/welcome_community.webp',
  );

  const _Slide(this.title, this.photo);
  final String title, photo;

  static int get last => values.length - 1;

  /// How much of this slide shows at [at]. Past the last slide comes the
  /// first one again.
  double weight(double at) {
    final apart = (index - at).abs();
    return math.max(0.0, 1 - math.min(apart, values.length - apart));
  }

  bool leads(double at) => at.round() % values.length == index;
}

class WelcomeView extends StatefulWidget {
  const WelcomeView({super.key});

  @override
  State<WelcomeView> createState() => _WelcomeViewState();
}

class _WelcomeViewState extends State<WelcomeView>
    with SingleTickerProviderStateMixin {
  static const _settle = Duration(milliseconds: 300);
  late final _position = AnimationController(
    vsync: this,
    upperBound: _Slide.values.length.toDouble(),
  );

  /// Long enough to read a slide.
  static const _stay = Duration(seconds: 4);
  Timer? _next;
  late double _dragOrigin, _dragPosition;
  int _selected = 0;
  double? _imageScale;

  void _show(int index) {
    if (index < 0 || index >= _Slide.values.length) return;
    setState(() => _selected = index);
    if (Motion.still(context)) {
      _position.value = index.toDouble();
    } else {
      _land();
      _position.animateTo(
        index.toDouble(),
        duration: _settle,
        curve: Curves.easeOut,
      );
    }
    _wait();
  }

  /// On the way from the last slide to the first: takes the nearer one.
  void _land() {
    if (_position.value <= _Slide.last) return;
    _position.value = _Slide.discover.leads(_position.value)
        ? 0
        : _Slide.last.toDouble();
  }

  /// Moves on by itself, unless another page is open, or the person asked for
  /// less movement or has the page read out.
  void _wait() {
    _next?.cancel();
    if (Motion.still(context) ||
        MediaQuery.accessibleNavigationOf(context) ||
        ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    _next = Timer(_stay, () async {
      final next = _selected + 1;
      setState(() => _selected = next % _Slide.values.length);
      _wait();
      try {
        await _position
            .animateTo(
              next.toDouble(),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeInOut,
            )
            .orCancel;
      } on TickerCanceled {
        return;
      }
      if (mounted && next == _Slide.values.length) _position.value = 0;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.still(context)) _position.value = _selected.toDouble();
    _wait();
    final scale = MediaQuery.devicePixelRatioOf(context);
    if (_imageScale != scale) {
      _imageScale = scale;
      for (final slide in _Slide.values) {
        precacheImage(AssetImage(slide.photo), context);
      }
    }
  }

  @override
  void dispose() {
    _next?.cancel();
    _position.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final forward = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Brand.forest,
        body: DecoratedBox(
          key: const ValueKey('welcome-background'),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment(-.1, .02),
              end: Alignment(-.04, 1),
              colors: [Color(0x17000000), Color(0xD6000000)],
            ),
          ),
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                  _show(_selected + forward),
              const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                  _show(_selected - forward),
            },
            child: Focus(
              autofocus: true,
              child: LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: (_) {
                    _next?.cancel();
                    _position.stop();
                    _land();
                    _dragOrigin = _dragPosition = _position.value;
                  },
                  onHorizontalDragUpdate: (event) {
                    _dragPosition =
                        (_dragPosition -
                                forward * event.delta.dx / box.maxWidth)
                            .clamp(0.0, _Slide.last.toDouble());
                    if (!Motion.still(context)) _position.value = _dragPosition;
                  },
                  onHorizontalDragEnd: (event) {
                    final speed = -forward * (event.primaryVelocity ?? 0);
                    final target = speed.abs() > 450
                        ? (speed > 0
                              ? _dragOrigin.floor() + 1
                              : _dragOrigin.ceil() - 1)
                        : _dragPosition.round();
                    final next = target.clamp(0, _Slide.values.length - 1);
                    if (next != _selected) Feel.pick();
                    _show(next);
                  },
                  onHorizontalDragCancel: () => _show(_selected),
                  child: _WelcomePage(
                    position: _position,
                    selected: _selected,
                    onSelect: _show,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage({
    required this.position,
    required this.selected,
    required this.onSelect,
  });
  final Animation<double> position;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      // Keep the portrait artboard proportions. A short viewport or large
      // text can scroll vertically without shrinking the controls to fit.
      final width = math.min(
        box.maxWidth,
        (box.maxHeight * 402 / 874).clamp(340.0, 480.0),
      );
      final largeText = MediaQuery.textScalerOf(context).scale(40) > 44;
      return SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: box.maxHeight),
          child: Center(
            child: SizedBox(
              width: width,
              child: FittedBox(
                fit: BoxFit.fitWidth,
                child: SizedBox(
                  width: 402,
                  child: Column(
                    children: [
                      _Artwork(position),
                      Padding(
                        padding: const EdgeInsets.only(left: 20, right: 14),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 126),
                          child: _SlideLayers(
                            position: position,
                            builder: (slide) {
                              final title = slide.title.replaceAll('\n', ' ');
                              return Semantics(
                                header: true,
                                label: title,
                                excludeSemantics: true,
                                child: KText(
                                  largeText ? title : slide.title,
                                  h(40),
                                  color: Colors.white,
                                  align: TextAlign.center,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      _Indicators(
                        position: position,
                        selected: selected,
                        onSelect: onSelect,
                      ),
                      const SizedBox(height: 21),
                      Tap(
                        label: 'Sign up',
                        onTap: () => context.push('/sign-up'),
                        child: Container(
                          width: 335,
                          constraints: const BoxConstraints(minHeight: 70),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(35),
                          ),
                          child: ExcludeSemantics(
                            child: KText(
                              'Sign up',
                              m(20).copyWith(letterSpacing: 0),
                              color: Colors.black,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Tap(
                        label: 'Login',
                        onTap: () => context.push('/login'),
                        child: Container(
                          width: 160,
                          constraints: const BoxConstraints(minHeight: 56),
                          alignment: Alignment.center,
                          child: ExcludeSemantics(
                            child: KText(
                              'Login',
                              m(20).copyWith(letterSpacing: 0),
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 47),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// All variants occupy the same frame. The tallest headline reserves space
/// even when hidden, so larger type never moves the actions between slides.
class _SlideLayers extends StatelessWidget {
  const _SlideLayers({
    required this.position,
    required this.builder,
    this.opaqueFrame = false,
  });
  final bool opaqueFrame;
  final Animation<double> position;
  final Widget Function(_Slide) builder;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      for (final slide in _Slide.values)
        AnimatedBuilder(
          animation: position,
          child: builder(slide),
          builder: (_, child) {
            final at = position.value;
            final weight = slide.weight(at);
            // The first slide lies under the last one.
            final under = at > _Slide.last ? 0 : at.floor();
            // Opaque artwork dissolves over a solid lower image. Fading both
            // would expose the background halfway through every swipe.
            final opacity = opaqueFrame && under == slide.index ? 1.0 : weight;
            final active = slide.leads(at);
            return ExcludeSemantics(
              excluding: !active,
              child: IgnorePointer(
                ignoring: !active,
                child: Opacity(opacity: opacity, child: child),
              ),
            );
          },
        ),
    ],
  );
}

class _Artwork extends StatelessWidget {
  const _Artwork(this.position);
  final Animation<double> position;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        height: 486,
        child: Stack(
          children: [
            Positioned(
              left: 73,
              top: 127,
              child: _SlideLayers(
                position: position,
                opaqueFrame: true,
                builder: (slide) {
                  final first = slide == _Slide.discover;
                  final photo = Photo(
                    slide.photo,
                    width: 272,
                    height: 310,
                    radius: 50,
                    zoom: first ? 1.15 : 1,
                    align: first ? Alignment.centerRight : Alignment.center,
                  );
                  return slide == _Slide.community
                      ? Transform.flip(flipX: true, child: photo)
                      : photo;
                },
              ),
            ),
            Positioned(
              left: 17,
              top: 178,
              child: _SlideLayers(
                position: position,
                opaqueFrame: true,
                builder: _Badge.new,
              ),
            ),
            Positioned(
              left: 281,
              top: 331,
              child: Container(
                width: 107,
                height: 50,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(45),
                ),
                child: const Wordmark(height: 16, color: Color(0xFF182700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.slide);
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final (left, right) = switch (slide) {
      _Slide.discover => (
        const KIcon(KIcons.tiktok, size: 20, color: Color(0xFFADADB0)),
        KIcons.welcomeInstagram,
      ),
      _Slide.brands => (
        const KIcon(KIcons.briefcase, size: 22, color: Colors.black),
        KIcons.link,
      ),
      _Slide.community => (
        const KIcon(KIcons.trendingUp, size: 24, color: Colors.black),
        KIcons.users,
      ),
    };
    return Container(
      width: 95,
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(40),
      ),
      child: Stack(
        children: [
          Container(
            width: 83,
            height: 36,
            padding: const EdgeInsets.only(left: 7),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: const Color(0xFFF6F6F6),
              borderRadius: BorderRadius.circular(35),
            ),
            child: left,
          ),
          Positioned(
            right: 0,
            child: Container(
              width: 47,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Brand.green,
                border: Border.all(color: Colors.white),
                borderRadius: BorderRadius.circular(35),
              ),
              child: KIcon(
                right,
                size: slide == _Slide.discover ? 18.4 : 24,
                color: slide == _Slide.discover
                    ? const Color(0xFF182700)
                    : Colors.black,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Indicators extends StatelessWidget {
  const _Indicators({
    required this.position,
    required this.selected,
    required this.onSelect,
  });
  final Animation<double> position;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 112,
    height: 48,
    child: Stack(
      alignment: Alignment.center,
      children: [
        AnimatedBuilder(
          animation: position,
          builder: (_, _) => Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              for (final slide in _Slide.values)
                Builder(
                  builder: (_) {
                    final weight = slide.weight(position.value);
                    return Container(
                      width: 8 + 12 * weight,
                      height: 8,
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          const Color(0x4DFFFFFF),
                          Colors.white,
                          weight,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
        Row(
          children: [
            for (final slide in _Slide.values)
              Semantics(
                button: true,
                selected: selected == slide.index,
                label:
                    'Welcome slide ${slide.index + 1} of ${_Slide.values.length}',
                child: InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => onSelect(slide.index),
                  child: SizedBox(
                    width: slide.index == 1 ? 24 : 44,
                    height: 48,
                  ),
                ),
              ),
          ],
        ),
      ],
    ),
  );
}
