import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// A product photo, contained, or an empty well when [url] is missing.
class CatalogImage extends StatelessWidget {
  /// Creates an image for [url].
  const CatalogImage({required this.url, super.key});

  /// Public image URL, or null when the product has no key.
  final String? url;

  @override
  Widget build(BuildContext context) {
    final resolved = url;
    if (resolved == null) {
      return const _ImageWell();
    }
    return CachedNetworkImage(
      imageUrl: resolved,
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, _) => const _ImageWell(),
      errorWidget: (_, _, _) => const _ImageWell(),
    );
  }
}

class _ImageWell extends StatelessWidget {
  const _ImageWell();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Theme.of(context).colorScheme.surfaceDim,
      child: const SizedBox.expand(),
    );
  }
}
