import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../kit.dart';

/// Caller keeps its draft and only receives a reference after committing the file.
Future<String?> chooseAttachment(
  BuildContext context,
  FileUse use, {
  int? maxBytes,
}) async {
  final service = context.read<UploadService>();
  PickedUpload? file;
  try {
    file = await service.pick(use);
  } on MissingPluginException {
    if (context.mounted) {
      toast(context, 'File selection is unavailable on this device.');
    }
    return null;
  } on PlatformException catch (error) {
    if (context.mounted) {
      toast(
        context,
        use == FileUse.camera
            ? 'Camera unavailable. Choose a file instead.'
            : (error.code == 'busy'
                  ? 'A file picker is already open.'
                  : 'Could not open the picker. Try again.'),
      );
    }
    return null;
  } catch (_) {
    if (context.mounted) {
      toast(context, 'Could not open the picker. Try choosing the file again.');
    }
    return null;
  }
  if (file == null) return null;
  try {
    if (!context.mounted) return null;
    return await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: false,
      enableDrag: false,
      sheetAnimationStyle: Motion.still(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => _UploadSheet(file!, service, maxBytes),
    );
  } finally {
    try {
      await file.release?.call();
    } on PlatformException {
      /* The picker already closed. */
    }
  }
}

enum _Phase { copying, cancelling, failed, done }

class _UploadSheet extends StatefulWidget {
  const _UploadSheet(this.file, this.service, this.maxBytes);
  final PickedUpload file;
  final UploadService service;
  final int? maxBytes;
  @override
  State<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends State<_UploadSheet> {
  var _phase = _Phase.copying;
  var _control = UploadControl();
  int _written = 0;
  String? _reference;
  String _reason = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
  }

  Future<void> _start() async {
    late final UploadControl attempt;
    bool current() => mounted && identical(attempt, _control);
    attempt = UploadControl(
      onCommit: () {
        if (current() && _phase == _Phase.copying) setState(() {});
      },
    );
    setState(() {
      _control = attempt;
      _phase = _Phase.copying;
      _written = 0;
    });
    try {
      final result = await widget.service.save(widget.file, attempt, (count) {
        if (current() && _phase == _Phase.copying && count > _written) {
          setState(() => _written = count);
        }
      }, maxBytes: widget.maxBytes);
      if (!current()) return;
      // A provider may finish an in-flight read after cancellation.
      attempt.check();
      setState(() {
        _reference = result;
        _phase = _Phase.done;
      });
    } catch (error) {
      if (!mounted || !identical(attempt, _control)) return;
      if (error is UploadCancelled || _phase == _Phase.cancelling) {
        Navigator.of(context).pop();
        return;
      }
      setState(() {
        _phase = _Phase.failed;
        _reason = error is FormatException
            ? error.message
            : 'Could not save this file. Your draft is still here.';
      });
    }
  }

  @override
  void dispose() {
    _control.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.file.size;
    final known = total != null;
    final done = _phase == _Phase.done;
    final progress = known
        ? (total == 0 ? (done ? 1.0 : 0.0) : (_written / total).clamp(0.0, 1.0))
        : null;
    final bytes = known
        ? '${groupDigits(_written)} of ${groupDigits(total)} bytes'
        : '${groupDigits(_written)} bytes copied';
    final percent = progress == null ? null : '${(progress * 100).floor()}%';
    final state = switch (_phase) {
      _Phase.copying => 'Uploading your file',
      _Phase.cancelling => 'Cancelling upload',
      _Phase.failed => 'Upload interrupted',
      _Phase.done => 'Upload complete',
    };
    final caption = switch (_phase) {
      _Phase.failed => _reason,
      _Phase.done => 'Your file is ready on this device.',
      _Phase.cancelling => 'Discarding the incomplete copy…',
      _Phase.copying =>
        known && _written == total && total > 0
            ? 'Finishing the local copy…'
            : 'This may take a moment',
    };
    final description = known
        ? '$percent · ${_bytePair(_written, total)}'
        : '${groupDigits(_written)} bytes copied';
    return PopScope(
      canPop: _phase == _Phase.failed,
      child: KSheet(
        animateSize: false,
        child: VStack(18, [
          Semantics(
            header: true,
            namesRoute: true,
            child: KText(state, h(24), align: TextAlign.center),
          ),
          Semantics(
            liveRegion: true,
            child: KText(caption, r(16), align: TextAlign.center),
          ),
          if (done)
            FilePreview(_reference!, height: 240, radius: 28, named: false)
          else
            Opacity(
              opacity: .55,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: SizedBox(
                  height: 240,
                  child: FileStandIn(
                    fileLook(widget.file.name),
                    widget.file.name,
                  ),
                ),
              ),
            ),
          KCard(gap: 14, [
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Row(
                spacing: 16,
                children: [
                  KIcon(
                    RegExp(
                          r'\.(mp4|mov|png|jpe?g|webp)$',
                          caseSensitive: false,
                        ).hasMatch(widget.file.name)
                        ? KIcons.gallery
                        : KIcons.document,
                    size: 26,
                  ),
                  Expanded(child: KText(widget.file.name, b(16))),
                  _FileStatus(
                    phase: _phase,
                    progress: progress,
                    attempt: _control,
                  ),
                ],
              ),
            ),
            const HairLine(),
            Semantics(
              label: done ? 'File saved' : 'File progress',
              value: percent == null
                  ? '$bytes, total size unavailable'
                  : '$percent, $bytes',
              child: ExcludeSemantics(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: KText(description, b(16)),
                ),
              ),
            ),
          ]),
          if (_phase == _Phase.copying || _phase == _Phase.cancelling)
            Btn(
              'Cancel upload',
              () {
                if (!_control.canCancel) return;
                _control.cancel();
                setState(() => _phase = _Phase.cancelling);
              },
              enabled: _phase == _Phase.copying && _control.canCancel,
              kind: BtnKind.light,
            ),
          if (_phase == _Phase.failed) ...[
            Btn('Retry', () {
              if (_phase == _Phase.failed) _start();
            }),
            Btn(
              'Back to draft',
              () => Navigator.pop(context),
              kind: BtnKind.light,
            ),
          ],
          if (done)
            Btn(
              'Done',
              () => Navigator.pop(context, _reference),
              kind: BtnKind.light,
            ),
        ]),
      ),
    );
  }
}

/// Interpolates only the glyph. The text and accessibility value use the
/// measured bytes, and the transfer owns the transition to success.
class _FileStatus extends StatelessWidget {
  const _FileStatus({
    required this.phase,
    required this.progress,
    required this.attempt,
  });
  final _Phase phase;
  final double? progress;
  final UploadControl attempt;

  @override
  Widget build(BuildContext context) {
    final still = Motion.still(context);
    final target = progress;
    final track = context.k.quietStrong;
    Widget ring(double? value) => CircularProgressIndicator(
      constraints: const BoxConstraints.tightFor(width: 42, height: 42),
      padding: EdgeInsets.zero,
      value: value,
      strokeWidth: 5,
      strokeAlign: CircularProgressIndicator.strokeAlignInside,
      strokeCap: StrokeCap.round,
      color: Brand.green,
      backgroundColor: track,
    );

    final Widget glyph;
    if (phase == _Phase.done) {
      glyph = const CheckDot(size: 24);
    } else if (target == null && (still || phase != _Phase.copying)) {
      glyph = Container(
        width: 42,
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(width: 5, color: track),
        ),
        child: const KIcon(KIcons.moreH, size: 18),
      );
    } else if (target == null || still || phase != _Phase.copying) {
      glyph = ring(target);
    } else {
      glyph = TweenAnimationBuilder<double>(
        key: ObjectKey(attempt),
        tween: Tween<double>(begin: 0, end: target),
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        builder: (_, value, _) => ring(value),
      );
    }
    return ExcludeSemantics(
      child: SizedBox.square(
        key: const ValueKey('file-status-slot'),
        dimension: 42,
        child: Center(
          child: still
              ? glyph
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOut,
                  switchOutCurve: Curves.easeOut,
                  child: KeyedSubtree(
                    key: ValueKey(phase == _Phase.done),
                    child: glyph,
                  ),
                ),
        ),
      ),
    );
  }
}

String _bytePair(int written, int total) {
  final (unit, divisor) = total >= 1000000
      ? ('MB', 1000000)
      : total >= 1000
      ? ('KB', 1000)
      : ('bytes', 1);
  String amount(int bytes) =>
      (bytes / divisor).toStringAsFixed(bytes % divisor == 0 ? 0 : 1);
  return '${amount(written)} of ${amount(total)} $unit';
}

Future<void> showFileDetails(BuildContext context, String ref) =>
    showSheet<void>(
      context,
      attachmentName(ref),
      (sheet) => VStack(16, [
        if (isLocalAttachment(ref) && isImageAttachment(ref))
          Photo(ref, height: 220, radius: 24)
        else
          const KIcon(KIcons.document, size: 40),
        KText(
          isLocalAttachment(ref)
              ? 'File saved on this device.'
              : 'Sample attachment.',
          r(16),
        ),
        Btn('Close', () => Navigator.pop(sheet), kind: BtnKind.light),
      ]),
    );
