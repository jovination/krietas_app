import 'package:material_ui/material_ui.dart';

import '../../../core/kit.dart';
import '../../campaigns/views/campaign_views.dart';

typedef _Prompt = (String text, int seconds);

const _first = ('Say your name and what you make', 5);
const _topics = <(String photo, String title, String sub, List<_Prompt>)>[
  (
    Photos.joel,
    'How Krietas works',
    'Show finding a campaign and applying',
    [
      _first,
      ('Show how you find a campaign', 10),
      ('Explain how you apply', 10),
      ('Tell people how to join', 5),
    ],
  ),
  (
    Photos.joJackson,
    'How I get paid',
    'Tell the story of one paid job',
    [
      _first,
      ('Tell the story of one paid job', 10),
      ('Explain how the money reached you', 10),
      ('Share one thing new creators should know', 5),
    ],
  ),
  (
    Photos.ben,
    'Why I joined',
    'Say what changed for you',
    [
      _first,
      ('Tell what finding work was like before', 10),
      ('Say what changed, good or bad', 10),
      ('Tell people how to join', 5),
    ],
  ),
];

/// Practise a talking video with prompts on the screen. The camera itself is
/// not connected yet, so this plays the prompts over a photo.
class EarnRecordView extends StatefulWidget {
  const EarnRecordView(this.id, {super.key});

  final String id;

  @override
  State<EarnRecordView> createState() => _EarnRecordViewState();
}

class _EarnRecordViewState extends State<EarnRecordView> {
  int _step = 1, _topic = 0;

  void _to(int s) => setState(() => _step = s);

  @override
  Widget build(BuildContext context) {
    final (_, title, _, prompts) = _topics[_topic];
    void back() => _step == 1 ? goBack(context, '/c') : _to(_step - 1);
    return StepBack(
      step: _step,
      onStep: _to,
      child: switch (_step) {
        1 => KPage(
          key: const ValueKey(1),
          title: '',
          onBack: back,
          children: [
            const Heading(
              'What will you talk about?',
              'Pick one. You can change it later.',
            ),
            for (final (i, (photo, name, sub, _)) in _topics.indexed)
              KCard(
                padding: const EdgeInsets.all(12),
                onTap: () => setState(() {
                  _topic = i;
                  _step = 2;
                }),
                [
                  Row(
                    spacing: 14,
                    children: [
                      Photo(photo, width: 88, height: 88, radius: 26),
                      Expanded(child: TitleSub(name, sub)),
                      const KIcon(KIcons.arrowUpRight, size: 20),
                      const Gap(4),
                    ],
                  ),
                ],
              ),
          ],
        ),
        2 => KPage(
          key: const ValueKey(2),
          title: '',
          onBack: back,
          footer: [
            Btn('Record with prompts', () => _to(3)),
            Btn(
              'I already have a video',
              () => goBack(context, '/c/earn/${widget.id}/add'),
              kind: BtnKind.light,
            ),
          ],
          children: [
            Heading(
              title,
              'Four prompts, about 30 seconds. Use your own words.',
            ),
            KCard(gap: 18, [
              for (final (i, (text, s)) in prompts.indexed)
                Row(
                  spacing: 14,
                  children: [
                    _Number(i + 1),
                    Expanded(child: TitleSub(text, '$s seconds', size: 15)),
                  ],
                ),
            ]),
          ],
        ),
        3 => _Recorder(
          key: const ValueKey(3),
          prompts: prompts,
          onClose: () => _to(2),
          onDone: () => _to(4),
        ),
        _ => KPage(
          key: const ValueKey(4),
          title: '',
          onBack: back,
          footer: [
            Btn(
              'I posted it, add my link',
              () => goBack(context, '/c/earn/${widget.id}/add'),
            ),
            Btn('Record again', () => _to(3), kind: BtnKind.light),
          ],
          children: [
            const Heading(
              'Your video is ready',
              'Post it on your page, then add the link here.',
            ),
            VideoBox(
              Photos.reach,
              '0:30',
              () => VideoPreview.open(context, Photos.reach, title: title),
              height: 330,
            ),
            const Note(
              'This is a practice run. Nothing was filmed or saved, so record the real one in TikTok, Instagram or YouTube.',
              icon: KIcons.camera,
            ),
          ],
        ),
      },
    );
  }
}

class _Number extends StatelessWidget {
  const _Number(this.n);

  final int n;

  @override
  Widget build(BuildContext context) => Container(
    width: 30,
    height: 30,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: Skeleton.of(context) ? null : Brand.green,
      shape: BoxShape.circle,
    ),
    child: KText('$n', b(14), color: Colors.black),
  );
}

class _Recorder extends StatefulWidget {
  const _Recorder({
    super.key,
    required this.prompts,
    required this.onClose,
    required this.onDone,
  });

  final List<_Prompt> prompts;
  final VoidCallback onClose, onDone;

  @override
  State<_Recorder> createState() => _RecorderState();
}

class _RecorderState extends State<_Recorder>
    with SingleTickerProviderStateMixin {
  late final int _total = widget.prompts.fold(0, (a, p) => a + p.$2);
  late final _c =
      AnimationController(
        vsync: this,
        duration: Duration(seconds: _total),
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) widget.onDone();
      });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _tap() {
    if (_c.isAnimating) {
      _c.stop();
      widget.onDone();
    } else {
      _c.forward();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) => LightStatusBar(
    scrim: true,
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Photo(
        Photos.reach,
        shade: Shades.post,
        child: SizedBox.expand(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              topInset(context),
              20,
              bottomInset(context) + 10,
            ),
            child: AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final at = _c.value * _total;
                var start = 0, now = 0;
                while (now < widget.prompts.length - 1 &&
                    at >= start + widget.prompts[now].$2) {
                  start += widget.prompts[now].$2;
                  now++;
                }
                final (text, seconds) = widget.prompts[now];
                final next = now + 1 < widget.prompts.length
                    ? 'Next: ${widget.prompts[now + 1].$1}'
                    : 'Last one';
                return Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GlassBadge(
                          'Practice · 0:${at.floor().toString().padLeft(2, '0')}',
                          dot: _c.isAnimating,
                          tone: Tone.wait,
                        ),
                        RoundBtn(
                          KIcons.x,
                          widget.onClose,
                          label: 'Close',
                          onPhoto: true,
                        ),
                      ],
                    ),
                    const Spacer(),
                    Glass.photo(
                      radius: 30,
                      color: const Color(0x99000000),
                      padding: const EdgeInsets.all(18),
                      child: VStack(8, [
                        Row(
                          spacing: 6,
                          children: [
                            for (var i = 0; i < widget.prompts.length; i++)
                              Expanded(
                                child: Track(
                                  i < now
                                      ? 1
                                      : i > now
                                      ? 0
                                      : ((at - start) / seconds).clamp(0, 1),
                                  height: 4,
                                  bg: const Color(0x59FFFFFF),
                                  slow: false,
                                ),
                              ),
                          ],
                        ),
                        KText(
                          'Prompt ${now + 1} of ${widget.prompts.length} · $seconds seconds',
                          r(13),
                          color: Colors.white,
                        ),
                        KText(text, h(24), color: Colors.white),
                        KText(next, r(13), color: const Color(0xCCFFFFFF)),
                      ]),
                    ),
                    const Gap(18),
                    KText(
                      _c.isAnimating ? 'Tap to finish' : 'Tap to start',
                      b(14),
                      color: Colors.white,
                    ),
                    const Gap(12),
                    Tap(
                      label: _c.isAnimating ? 'Finish' : 'Start',
                      onTap: _tap,
                      child: Container(
                        width: 80,
                        height: 80,
                        padding: EdgeInsets.all(_c.isAnimating ? 22 : 6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                        ),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF3B30),
                            borderRadius: BorderRadius.circular(
                              _c.isAnimating ? 8 : 40,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    ),
  );
}
