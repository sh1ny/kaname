import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:kaname_ember_ui/kaname_ember_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/corp_portrait_io.dart'
    if (dart.library.js_interop) '../data/corp_portrait_web.dart';

Future<ui.Image> _decode(Uint8List bytes) async {
  final codec = await ui.instantiateImageCodec(bytes);
  try {
    return (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
}

/// A single frame owned by the row, never by an ImageProvider or image cache.
final class CorpPortrait extends StatefulWidget {
  const CorpPortrait(
    this.portrait, {
    this.size = 32,
    this.decode = _decode,
    super.key,
  });
  final String? portrait;
  final double size;
  final Future<ui.Image> Function(Uint8List) decode;
  @override
  State<CorpPortrait> createState() => _CorpPortraitState();
}

class _CorpPortraitState extends State<CorpPortrait> {
  PortraitRequest? _request;
  ui.Image? _image;
  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(CorpPortrait old) {
    super.didUpdateWidget(old);
    if (old.portrait != widget.portrait) {
      _clear();
      unawaited(_load());
    }
  }

  void _clear() {
    _request?.cancel();
    _request = null;
    _image?.dispose();
    _image = null;
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  Future<void> _load() async {
    final id = int.tryParse(widget.portrait ?? '');
    if (id == null || id <= 0) return;
    final request = _request = PortraitRequest();
    try {
      final bytes = await request.read(id);
      if (!identical(request, _request)) return;
      final frame = await widget.decode(bytes);
      if (!identical(request, _request)) {
        frame.dispose();
        return;
      }
      setState(() => _image = frame);
    } on Exception {
      // A missing, invalid or blocked portrait leaves the generic picture.
    } finally {
      if (identical(_request, request)) _request = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = EmberColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: ClipOval(
          child: _image == null
              ? ColoredBox(
                  color: colors.hairlineStrong,
                  child: Icon(
                    Icons.person,
                    size: widget.size * .7,
                    color: colors.inkTertiary,
                  ),
                )
              : RawImage(image: _image, fit: BoxFit.cover),
        ),
      ),
    );
  }
}
