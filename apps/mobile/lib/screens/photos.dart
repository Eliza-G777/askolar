import 'dart:convert' show base64Encode;
import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../models.dart';

/// Takes one photo with the camera or from the gallery, made small enough to send on a slow connection.
/// Tests put their own function here.
Future<HandInPhoto?> Function(bool camera) pickPhoto = (camera) async {
  final file = await ImagePicker().pickImage(source: camera ? ImageSource.camera : ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 70);
  if (file == null) return null;
  final ext = file.name.toLowerCase().split('.').last;
  return HandInPhoto(await file.readAsBytes(), ext == 'png' || ext == 'webp' ? ext : 'jpg');
};

/// A picture from the gallery, small enough to be kept inside a row: a story's cover, a school's logo or cover.
Future<HandInPhoto?> Function({double width, double height}) pickCover = ({double width = 900, double height = 900}) async {
  final file = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: width, maxHeight: height, imageQuality: 60);
  if (file == null) return null;
  final ext = file.name.toLowerCase().split('.').last;
  return HandInPhoto(await file.readAsBytes(), ext == 'png' || ext == 'webp' ? ext : 'jpg');
};

/// The form in which such a picture is kept.
String pictureUrl(HandInPhoto p) => 'data:image/${p.type == 'jpg' ? 'jpeg' : p.type};base64,${base64Encode(p.bytes)}';

/// The bucket refuses anything larger.
const maxPhotoBytes = 5 * 1024 * 1024;

/// A row of photo thumbnails: the ones already sent ([paths]), then the ones waiting to be sent ([pending]).
/// Tapping one shows it full size. A remove button is shown where a remove function is given.
class PhotoStrip extends StatelessWidget {
  const PhotoStrip({super.key, required this.load, this.paths = const [], this.pending = const [], this.onRemovePath, this.onRemovePending, this.removeLabel = '', this.gone = '', this.tapToLoad});
  /// With data saving on: photos already sent wait for a tap, under this label.
  final String? tapToLoad;
  final Future<Uint8List> Function(String path) load;
  final List<String> paths;
  final List<HandInPhoto> pending;
  final void Function(String path)? onRemovePath;
  final void Function(HandInPhoto photo)? onRemovePending;
  final String removeLabel, gone;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, runSpacing: 10, children: [
        for (final p in paths) _Thumb(key: ValueKey(p), load: () => load(p), tapToLoad: tapToLoad, onRemove: onRemovePath == null ? null : () => onRemovePath!(p), removeLabel: removeLabel, gone: gone),
        for (final p in pending) _Thumb(key: ObjectKey(p), load: () async => p.bytes, onRemove: onRemovePending == null ? null : () => onRemovePending!(p), removeLabel: removeLabel, gone: gone),
      ]);
}

class _Thumb extends StatefulWidget {
  const _Thumb({super.key, required this.load, required this.onRemove, required this.removeLabel, required this.gone, this.tapToLoad});
  final Future<Uint8List> Function() load;
  final String? tapToLoad;
  final VoidCallback? onRemove;
  final String removeLabel, gone;
  @override
  State<_Thumb> createState() => _ThumbState();
}

class _ThumbState extends State<_Thumb> {
  late Future<Uint8List>? _bytes = widget.tapToLoad == null ? widget.load() : null;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SizedBox(
      width: 96,
      height: 96,
      child: FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, snap) {
          final data = snap.data;
          return Stack(fit: StackFit.expand, children: [
            Material(
              color: cs.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
              clipBehavior: Clip.antiAlias,
              child: _bytes == null
                  ? InkWell(
                      onTap: () => setState(() { _bytes = widget.load(); }),
                      child: Semantics(button: true, label: widget.tapToLoad, child: Tooltip(message: widget.tapToLoad!, excludeFromSemantics: true, child: const Icon(Icons.download_outlined))),
                    )
                  : data == null
                  ? Center(child: snap.hasError ? Tooltip(message: widget.gone, child: const Icon(Icons.broken_image_outlined)) : const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
                  : InkWell(
                      onTap: () => showDialog<void>(context: context, builder: (_) => Dialog.fullscreen(child: _FullPhoto(bytes: data))),
                      child: Image.memory(data, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined)),
                    ),
            ),
            if (widget.onRemove != null)
              Align(
                alignment: Alignment.topRight,
                child: IconButton.filledTonal(onPressed: widget.onRemove, tooltip: widget.removeLabel, visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, size: 18)),
              ),
          ]);
        },
      ),
    );
  }
}

class _FullPhoto extends StatelessWidget {
  const _FullPhoto({required this.bytes});
  final Uint8List bytes;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(),
        body: InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(bytes, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined, size: 48)))),
      );
}
