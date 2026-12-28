import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/previews/file_preview_service.dart';
import '../../../data/uploads/local_upload.dart';
import '../kit.dart';

enum FileLook { photo, video, page }

FileLook fileLook(String ref) {
  final name = attachmentName(ref).toLowerCase();
  if (RegExp(r'\.(mp4|mov|m4v|webm|3gp|mkv)$').hasMatch(name)) {
    return FileLook.video;
  }
  if (ref.startsWith('assets/') ||
      RegExp(r'\.(jpe?g|png|webp|gif|bmp|heic|heif|avif)$').hasMatch(name)) {
    return FileLook.photo;
  }
  // Sample versions have a title and no file name. They stand for a video.
  return name.contains('.') ? FileLook.page : FileLook.video;
}

/// What was really uploaded: the photo, a video frame or the first page.
/// [poster] stands in for sample videos, which have no file behind them.
class FilePreview extends StatefulWidget {
  const FilePreview(
    this.ref, {
    super.key,
    required this.height,
    this.width,
    this.radius = 32,
    this.poster,
    this.named = true,
    this.onRemove,
  });

  final String ref;
  final double height;
  final double? width;
  final double radius;
  final String? poster;

  /// Shows the file name on the picture.
  final bool named;
  final VoidCallback? onRemove;

  @override
  State<FilePreview> createState() => _FilePreviewState();
}

class _FilePreviewState extends State<FilePreview> {
  Future<Uint8List?>? _picture;
  String? _size;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(FilePreview old) {
    super.didUpdateWidget(old);
    if (old.ref != widget.ref) _load();
  }

  void _load() {
    _size = isLocalAttachment(widget.ref) ? attachmentSize(widget.ref) : null;
    _picture =
        isLocalAttachment(widget.ref) && fileLook(widget.ref) != FileLook.photo
        ? context.read<FilePreviewService>().picture(widget.ref)
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final look = fileLook(widget.ref);
    final small = widget.height < 100;
    final name = attachmentName(widget.ref);
    final photo = look == FileLook.photo
        ? (isLocalAttachment(widget.ref) || widget.ref.startsWith('assets/')
              ? widget.ref
              : widget.poster)
        : look == FileLook.video && !isLocalAttachment(widget.ref)
        ? widget.poster
        : null;
    final blank = FileStandIn(look, name, small: small);
    return Container(
      width: widget.width,
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: context.k.card,
        borderRadius: BorderRadius.circular(widget.radius),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Tap(
            label: 'View $name',
            onTap: () => openFile(context, widget.ref, poster: widget.poster),
            child: photo != null
                ? isLocalAttachment(photo)
                      // A file that has gone missing shows the plain frame.
                      ? Image(
                          image: localImage(photo),
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -.6),
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => blank,
                        )
                      : Photo(photo, align: const Alignment(0, -.6))
                : FutureBuilder(
                    future: _picture,
                    builder: (_, picture) => picture.data == null
                        ? blank
                        : Image.memory(
                            picture.data!,
                            fit: BoxFit.cover,
                            alignment: Alignment.topCenter,
                            gaplessPlayback: true,
                            errorBuilder: (_, _, _) => blank,
                          ),
                  ),
          ),
          if (look == FileLook.video)
            IgnorePointer(
              child: Center(
                child: Container(
                  width: small ? 26 : 64,
                  height: small ? 26 : 64,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0x73000000),
                    shape: BoxShape.circle,
                  ),
                  child: KIcon(
                    KIcons.playFill,
                    size: small ? 11 : 26,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (widget.named)
            Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x99000000),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: KText(
                      [name, ?_size].join(' · '),
                      m(13),
                      color: Colors.white,
                      max: 1,
                    ),
                  ),
                ),
              ),
            ),
          if (widget.onRemove != null)
            Positioned(
              top: 8,
              right: 8,
              // Dark enough to read on a white page as well as on a photo.
              child: Tap(
                onTap: widget.onRemove,
                label: 'Remove $name',
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: Color(0x99000000),
                    shape: BoxShape.circle,
                  ),
                  child: const KIcon(KIcons.x, size: 20, color: Colors.white),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Drawn page or empty frame, for a file with no picture (yet).
class FileStandIn extends StatelessWidget {
  const FileStandIn(this.look, this.name, {super.key, this.small = false});

  final FileLook look;
  final String name;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final k = context.k;
    if (look != FileLook.page || small) {
      return ColoredBox(
        color: k.quiet,
        child: look == FileLook.video
            ? null
            : Center(
                child: KIcon(
                  look == FileLook.page ? KIcons.document : KIcons.gallery,
                  size: small ? 22 : 40,
                ),
              ),
      );
    }
    final dot = name.lastIndexOf('.');
    return ColoredBox(
      color: k.card,
      child: Stack(
        children: [
          Center(
            child: FractionallySizedBox(
              heightFactor: .76,
              child: AspectRatio(
                aspectRatio: .72,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: k.quiet,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (final (i, w) in const [.6, 1, 1, .9, 1, .7].indexed)
                        FractionallySizedBox(
                          widthFactor: w.toDouble(),
                          child: Container(
                            height: i == 0 ? 7 : 4,
                            decoration: BoxDecoration(
                              color: i == 0 ? k.ink : k.lineStrong,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (dot > 0 && name.length - dot <= 6)
            Positioned(
              left: 12,
              top: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: Brand.green,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: KText(
                  name.substring(dot + 1).toUpperCase(),
                  b(11),
                  color: Colors.black,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The first file large, the rest two by two.
class FileGallery extends StatelessWidget {
  const FileGallery(
    this.files, {
    super.key,
    this.poster,
    this.height = 340,
    this.tile = 160,
    this.onRemove,
  });

  final List<String> files;
  final String? poster;
  final double height, tile;
  final ValueChanged<String>? onRemove;

  Widget _preview(String file, double height, double radius) => FilePreview(
    file,
    key: ValueKey(file),
    height: height,
    radius: radius,
    poster: poster,
    onRemove: onRemove == null ? null : () => onRemove!(file),
  );

  @override
  Widget build(BuildContext context) => VStack(12, [
    if (files.isNotEmpty) _preview(files.first, height, 32),
    for (var i = 1; i < files.length; i += 2)
      Row(
        spacing: 12,
        children: [
          Expanded(child: _preview(files[i], tile, 28)),
          Expanded(
            child: i + 1 < files.length
                ? _preview(files[i + 1], tile, 28)
                : const SizedBox.shrink(),
          ),
        ],
      ),
  ]);
}

/// One uploaded file in a list, with its own small picture.
class FileRow extends StatelessWidget {
  const FileRow(this.ref, {super.key, this.title, this.sub, this.poster});

  final String ref;
  final String? title, sub, poster;

  @override
  Widget build(BuildContext context) {
    final name = title ?? attachmentName(ref);
    return Tap(
      label: [name, ?sub].join(', '),
      onTap: () => openFile(context, ref, poster: poster),
      child: Row(
        spacing: 14,
        children: [
          ExcludeSemantics(
            child: IgnorePointer(
              child: FilePreview(
                ref,
                width: 56,
                height: 56,
                radius: 16,
                poster: poster,
                named: false,
              ),
            ),
          ),
          Expanded(child: TitleSub(name, sub)),
          KText('View', b(14)),
        ],
      ),
    );
  }
}

/// Opens one uploaded file: photos here, videos and pages in the phone's viewer.
Future<void> openFile(
  BuildContext context,
  String ref, {
  String? poster,
}) async {
  final local = isLocalAttachment(ref);
  switch (fileLook(ref)) {
    case FileLook.photo when local || ref.startsWith('assets/'):
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => PhotoPreview(ref),
        ),
      );
    case FileLook.video when !local && poster != null:
      await VideoPreview.open(context, poster);
    case _ when local:
      final shown = await context.read<FilePreviewService>().open(ref);
      if (!shown && context.mounted) await showFileDetails(context, ref);
    case _:
      await showFileDetails(context, ref);
  }
}

/// A photo on black. Pinch to look closer.
class PhotoPreview extends StatelessWidget {
  const PhotoPreview(this.ref, {super.key});

  final String ref;

  @override
  Widget build(BuildContext context) => LightStatusBar(
    child: Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            maxScale: 4,
            child: Image(
              image: isLocalAttachment(ref)
                  ? localImage(ref)
                  : AssetImage(ref) as ImageProvider,
              fit: BoxFit.contain,
              semanticLabel: attachmentName(ref),
              errorBuilder: (_, _, _) => const Center(
                child: KIcon(KIcons.gallery, size: 40, color: Colors.white),
              ),
            ),
          ),
          Positioned(
            top: topInset(context),
            right: 20,
            child: RoundBtn(
              KIcons.x,
              () => Navigator.pop(context),
              label: 'Close',
              onPhoto: true,
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomInset(context),
            child: IgnorePointer(
              child: KText(
                attachmentName(ref).split('/').last,
                b(16),
                color: Colors.white,
                max: 1,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
