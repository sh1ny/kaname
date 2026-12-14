import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../data/account_picture.dart';

/// A public account picture. Its neighbour supplies the accessible name.
final class AccountImage extends StatelessWidget {
  /// Keep [fallback] visible until the first decoded frame, including on error.
  const AccountImage({
    required this.picture,
    required this.id,
    required this.size,
    required this.fallback,
    this.client,
    super.key,
  });

  /// Kind of public image.
  final AccountPicture picture;

  /// Subject of the picture, absent for an unknown affiliation.
  final int? id;

  /// Reserved square in logical pixels.
  final double size;

  /// Character initials or organisation ticker, never an ID.
  final Widget fallback;

  /// Fixture client for a widget test. Production uses an anonymous transport.
  @visibleForTesting
  final http.Client? client;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox.square(
      dimension: size,
      child: id == null
          ? fallback
          : Image(
              image: _PictureSource((picture, id!, client)),
              fit: BoxFit.cover,
              frameBuilder: (_, child, frame, _) =>
                  frame == null ? fallback : child,
              errorBuilder: (_, _, _) => fallback,
            ),
    ),
  );
}

typedef _Key = (AccountPicture, int, http.Client?);

// The engine's image cache shares in-flight and completed frames across
// the chip, menu and cards. Nothing is written to the account store.
final class _PictureSource extends ImageProvider<_Key> {
  const _PictureSource(this.key);

  final _Key key;

  // Image compares providers on rebuild. Only a new subject or a remount
  // should try a failed request again.
  @override
  bool operator ==(Object other) => other is _PictureSource && other.key == key;

  @override
  int get hashCode => key.hashCode;

  @override
  Future<_Key> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(key);

  @override
  ImageStreamCompleter loadImage(_Key key, ImageDecoderCallback decode) =>
      MultiFrameImageStreamCompleter(codec: _load(key, decode), scale: 1);

  static Future<ui.Codec> _load(_Key key, ImageDecoderCallback decode) async {
    final (picture, id, client) = key;
    try {
      final bytes = await picture.read(id, client);
      return await decode(await ui.ImmutableBuffer.fromUint8List(bytes));
    } catch (_) {
      // Do not retry the mounted image. A later visit may try the key again.
      PaintingBinding.instance.imageCache.evict(key);
      rethrow;
    }
  }
}
