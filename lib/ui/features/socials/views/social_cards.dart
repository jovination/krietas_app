import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../../domain/models/models.dart';
import '../../../core/kit.dart';
import '../view_models/socials_view_model.dart';

/// The three social accounts, each opening in place. Needs a [SocialsViewModel].
class SocialCards extends StatelessWidget {
  const SocialCards({super.key});

  @override
  Widget build(BuildContext context) =>
      VStack(10, [for (final p in Platform.values) _SocialCard(p)]);
}

class _SocialCard extends StatelessWidget {
  const _SocialCard(this.p);

  final Platform p;

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<SocialsViewModel>();
    final a = vm.accounts[p]!;
    final step = vm.step(p);
    final handle = vm.handles[p] ?? '';
    final wait =
        step == SocialStep.checking ||
        step == SocialStep.reading ||
        step == SocialStep.updating;
    final sub = switch (step) {
      SocialStep.idle => 'Not connected',
      SocialStep.typing => 'Use a public account',
      SocialStep.checking => 'Finding account…',
      SocialStep.reading => 'Reading followers…',
      SocialStep.updating => 'Updating…',
      SocialStep.removing => 'Remove these followers?',
      _ => '${a.handle}\n${a.followers} · ${a.er} ER',
    };
    return AnimatedSize(
      duration: Motion.of(context, Motion.move),
      curve: Motion.smooth,
      alignment: Alignment.topCenter,
      child: KCard(radius: 28, padding: const EdgeInsets.all(16), [
        Tap(
          label: '${p.label}, $sub',
          onTap: switch (step) {
            SocialStep.connected => () => vm.show(p, SocialStep.open),
            SocialStep.open => () => vm.show(p, null),
            _ => null,
          },
          child: Row(
            spacing: 12,
            children: [
              RowIcon(p.icon),
              Expanded(child: TitleSub(p.label, sub, subSize: 13)),
              if (step == SocialStep.idle)
                SmallBtn('Connect', () => vm.show(p, SocialStep.typing)),
              if (step == SocialStep.typing)
                RoundBtn(
                  KIcons.x,
                  () => vm.show(p, null),
                  label: 'Close',
                  iconSize: 18,
                  size: 44,
                ),
              if (wait) const Spinner(size: 28),
              if (step == SocialStep.connected || step == SocialStep.open)
                const CheckDot(size: 28),
            ],
          ),
        ),
        if (step == SocialStep.typing) ...[
          Field(
            'Your public ${p.label} handle',
            hint: '@username',
            onChanged: (v) => vm.type(p, v),
          ),
          Btn(
            'Connect ${p.label}',
            () => vm.connect(p),
            enabled: handle.isNotEmpty,
          ),
        ],
        if (step == SocialStep.open)
          _two(
            context,
            'Refresh',
            () => vm.refresh(p),
            'Remove',
            () => vm.show(p, SocialStep.removing),
          ),
        if (step == SocialStep.removing)
          _two(
            context,
            'Keep it',
            () => vm.show(p, null),
            'Remove',
            () => vm.remove(p),
            danger: true,
          ),
      ]),
    );
  }

  Widget _two(
    BuildContext context,
    String a,
    VoidCallback onA,
    String b,
    VoidCallback onB, {
    bool danger = false,
  }) => Row(
    spacing: 10,
    children: [
      Expanded(child: SoftBtn(a, onA)),
      Expanded(
        child: danger ? Btn(b, onB, kind: BtnKind.danger) : SoftBtn(b, onB),
      ),
    ],
  );
}

/// Grey full-height button for choices inside a white card.
class SoftBtn extends StatelessWidget {
  const SoftBtn(this.label, this.onTap, {super.key});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    label: label,
    onTap: onTap,
    child: Container(
      height: 54,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.k.quiet,
        borderRadius: BorderRadius.circular(27),
      ),
      child: KText(label, b(17)),
    ),
  );
}

/// Gives the social cards their state.
class SocialsScope extends StatelessWidget {
  const SocialsScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (c) => SocialsViewModel(c.read()),
    child: child,
  );
}
