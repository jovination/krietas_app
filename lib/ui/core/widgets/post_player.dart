import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/use_cases/post_link.dart';
import '../kit.dart';
import 'player_page.dart';

/// True when [link] is a post or a video that plays inside the app.
bool playsHere(String link) =>
    PostLink.of(link) != null ||
    RegExp(
      r'^https://[^?#]+\.(mp4|mov|m4v|webm)([?#]|$)',
      caseSensitive: false,
    ).hasMatch(link);

/// Plays a post or a video inside the app. Other links open in the browser.
Future<void> openPost(
  BuildContext context,
  String link, {
  String photo = '',
  String title = '',
}) => playsHere(link)
    ? Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => PostPlayer(link, photo: photo, title: title),
        ),
      )
    : openPublicWebsite(context, link);

/// A post or a video that fills the screen. A photo post shows its photos.
class PostPlayer extends StatefulWidget {
  const PostPlayer(this.link, {super.key, this.photo = '', this.title = ''});

  /// [photo] is seen until the video starts, and when there is none.
  final String link, photo, title;

  @override
  State<PostPlayer> createState() => _PostPlayerState();
}

class _PostPlayerState extends State<PostPlayer> {
  final _run = ValueNotifier<MethodChannel?>(null);
  double _length = 0;

  /// Apart from the rest, so that the video is left alone while it plays.
  final _now = ValueNotifier<double>(0);
  bool _playing = false, _started = false;

  /// Set when there is no video to play.
  List<String>? _photos;

  late final _patience = Timer(const Duration(seconds: 25), () {
    if (mounted && !_started) setState(() => _photos ??= [widget.photo]);
  });
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _patience;
    _life = AppLifecycleListener(
      onHide: () {
        if (_playing) _toggle();
      },
    );
  }

  @override
  void dispose() {
    _patience.cancel();
    _life.dispose();
    _run.value?.setMethodCallHandler(null);
    _run.dispose();
    _now.dispose();
    super.dispose();
  }

  void _made(int id) {
    _run.value = MethodChannel('krietas/player/$id')
      ..setMethodCallHandler((call) async => _heard('${call.arguments}'));
  }

  void _heard(String title) {
    const mark = 'krietas:';
    if (!mounted || !title.startsWith(mark)) return;
    final Map<String, dynamic> said;
    try {
      said = Map.from(jsonDecode(title.substring(mark.length)) as Map);
    } on FormatException {
      return;
    }
    double seconds(String key) => switch (said[key]) {
      final num n when n.isFinite => n.toDouble(),
      _ => 0,
    };
    if (said['photos'] != null) {
      unawaited(_readPhotos());
      return;
    }
    _now.value = seconds('now');
    final length = seconds('length'), playing = said['playing'] == true;
    final failed = said['failed'] == true && !_started;
    final started = _started || playing && _now.value > 0;
    if (!failed &&
        length == _length &&
        playing == _playing &&
        started == _started) {
      return;
    }
    setState(() {
      if (failed) _photos = [widget.photo];
      _length = length;
      _playing = playing;
      _started = started;
    });
  }

  Future<void> _readPhotos() async {
    final all = await _run.value?.invokeMethod<String>(
      'run',
      'JSON.stringify(krietas.photos)',
    );
    if (!mounted || all == null) return;
    setState(() => _photos = [for (final p in jsonDecode(all) as List) '$p']);
  }

  void _tell(String what) => _run.value?.invokeMethod<void>('run', what);

  void _toggle() {
    _tell('krietas.toggle()');
    setState(() => _playing = !_playing);
  }

  void _seek(double part) {
    _tell('krietas.seek($part)');
    _now.value = part * _length;
  }

  @override
  Widget build(BuildContext context) {
    final photos = _photos?.where((p) => p.isNotEmpty).toList();
    return LightStatusBar(
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Semantics(
          label: widget.title,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (photos == null) ...[
                _WebPlayer(playerPage(widget.link), _made),
                if (!_started) ...[
                  if (widget.photo.isEmpty)
                    const ColoredBox(color: Colors.black)
                  else
                    Photo(widget.photo),
                  const Center(child: Spinner(color: Colors.white)),
                ],
              ] else if (photos.isEmpty)
                Center(
                  child: KText(
                    'This post can’t be shown right now',
                    r(15),
                    color: Colors.white,
                  ),
                )
              else
                PhotoPages(photos),
              ValueListenableBuilder(
                valueListenable: _now,
                builder: (context, now, _) => PlayerControls(
                  playing: _playing,
                  now: now,
                  length: _length,
                  shown: photos == null && _started,
                  onToggle: _toggle,
                  onSeek: _seek,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Photos as large as the screen. Swipe for the next one.
class PhotoPages extends StatefulWidget {
  const PhotoPages(this.photos, {super.key});

  final List<String> photos;

  @override
  State<PhotoPages> createState() => _PhotoPagesState();
}

class _PhotoPagesState extends State<PhotoPages> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final n = widget.photos.length;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView(
          onPageChanged: (i) {
            Feel.pick();
            setState(() => _at = i);
          },
          children: [
            for (final (i, p) in widget.photos.indexed)
              Semantics(
                label: 'Photo ${i + 1} of $n',
                image: true,
                child: Photo(p),
              ),
          ],
        ),
        if (n > 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: bottomInset(context),
            child: IgnorePointer(
              child: Center(
                child: Glass.label(
                  radius: 30,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: n > 15
                      ? KText('${_at + 1} / $n', b(13), color: Colors.white)
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 6,
                          children: [
                            for (var i = 0; i < n; i++)
                              AnimatedContainer(
                                duration: Motion.of(context, Motion.quick),
                                curve: Motion.smooth,
                                width: i == _at ? 18 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i == _at
                                      ? Colors.white
                                      : const Color(0x80FFFFFF),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                          ],
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The phone's own web view, made in AppDelegate.swift and WebPlayer.kt.
/// Touches go to the controls above it.
class _WebPlayer extends StatelessWidget {
  const _WebPlayer(this.page, this.onMade);

  final String page;
  final ValueChanged<int> onMade;

  static const _type = 'krietas/player';

  @override
  Widget build(BuildContext context) {
    final setup = {'page': page, 'script': videoScript};
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => UiKitView(
        viewType: _type,
        creationParams: setup,
        creationParamsCodec: const StandardMessageCodec(),
        hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        onPlatformViewCreated: onMade,
      ),
      // The phone puts the video on the screen itself, without a copy of
      // every frame through Flutter.
      TargetPlatform.android => PlatformViewLink(
        viewType: _type,
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const {},
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        ),
        onCreatePlatformView: (made) =>
            PlatformViewsService.initExpensiveAndroidView(
                id: made.id,
                viewType: _type,
                layoutDirection: TextDirection.ltr,
                creationParams: setup,
                creationParamsCodec: const StandardMessageCodec(),
              )
              ..addOnPlatformViewCreatedListener(made.onPlatformViewCreated)
              ..addOnPlatformViewCreatedListener(onMade)
              ..create(),
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
