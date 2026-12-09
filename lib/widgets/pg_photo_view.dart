import 'dart:convert';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../services/sqz_codec.dart';

/// Displays `sqz1:...` Base64 packets, `data:image/...;base64,...` URIs, or `http...` URLs.
class PgPhotoView extends StatelessWidget {
  const PgPhotoView({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholder,
    this.errorWidget,
  });

  final String source;
  final BoxFit fit;
  final double? width;
  final double? height;
  final Widget? placeholder;
  final Widget? errorWidget;

  @override
  Widget build(BuildContext context) {
    if (SqzCodec.isSqz(source)) {
      final bytes = SqzCodec.decode(source);
      if (bytes != null) {
        return Image.memory(
          bytes,
          fit: fit,
          width: width,
          height: height,
          errorBuilder: (_, _, _) => errorWidget ?? const SizedBox.shrink(),
        );
      }
      return errorWidget ?? const SizedBox.shrink();
    }

    if (source.startsWith('data:image')) {
      final commaIdx = source.indexOf(',');
      if (commaIdx != -1) {
        try {
          final bytes = base64Decode(source.substring(commaIdx + 1));
          return Image.memory(
            bytes,
            fit: fit,
            width: width,
            height: height,
            errorBuilder: (_, _, _) =>
                errorWidget ?? const SizedBox.shrink(),
          );
        } catch (_) {
          return errorWidget ?? const SizedBox.shrink();
        }
      }
    }

    return CachedNetworkImage(
      imageUrl: source,
      fit: fit,
      width: width,
      height: height,
      placeholder: placeholder != null ? (_, _) => placeholder! : null,
      errorWidget: errorWidget != null ? (_, _, _) => errorWidget! : null,
    );
  }
}
