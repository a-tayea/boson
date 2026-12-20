import 'dart:async';

import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Design mock uses an 8 dp active dot and a 6 dp inactive dot.
const _activeDotSize = 8.0;
const _inactiveDotSize = 6.0;
const _dotPillOpacity = 0.9;

/// Swipeable photos for the selected variant.
///
/// Page index stays in this widget. Key it with the resolved variant id so
/// a selection change recreates state on the first page.
class ProductImageCarousel extends StatefulWidget {
  /// Creates a carousel for [paths].
  ///
  /// An empty [paths] list still shows one empty well.
  const ProductImageCarousel({
    required this.paths,
    required this.productName,
    super.key,
  });

  /// Finds the page-dot pill. Hidden when there is only one image.
  static const dotsKey = Key('product-image-carousel-dots');

  /// Relative storage keys in display order. Empty means one empty well.
  final List<String> paths;

  /// Product name used in the image semantics label.
  final String productName;

  @override
  State<ProductImageCarousel> createState() => _ProductImageCarouselState();
}

class _ProductImageCarouselState extends State<ProductImageCarousel> {
  late final PageController _controller;
  var _index = 0;

  int get _pageCount => widget.paths.isEmpty ? 1 : widget.paths.length;

  @override
  void initState() {
    super.initState();
    _controller = PageController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _precacheNext();
    });
  }

  @override
  void didUpdateWidget(covariant ProductImageCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_index >= _pageCount) {
      _index = 0;
      if (_controller.hasClients) {
        _controller.jumpToPage(0);
      }
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _precacheNext();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final pageCount = _pageCount;
    return Semantics(
      label:
          '${widget.productName}. ${l10n.productImageIndex(_index + 1, pageCount)}',
      image: true,
      child: ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(BosonRadii.lg),
            child: ColoredBox(
              color: scheme.surfaceDim,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PageView.builder(
                    controller: _controller,
                    itemCount: pageCount,
                    physics: pageCount > 1
                        ? null
                        : const NeverScrollableScrollPhysics(),
                    onPageChanged: _onPageChanged,
                    itemBuilder: (context, index) {
                      return CatalogImage(url: _urlFor(index));
                    },
                  ),
                  if (pageCount > 1)
                    Align(
                      alignment: AlignmentDirectional.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          bottom: BosonSpacing.md,
                        ),
                        child: _PageDots(
                          key: ProductImageCarousel.dotsKey,
                          count: pageCount,
                          index: _index,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onPageChanged(int index) {
    setState(() => _index = index);
    _precacheNext();
  }

  String? _urlFor(int index) {
    if (widget.paths.isEmpty) {
      return null;
    }
    return context.read<CatalogImageUrls>().urlFor(widget.paths[index]);
  }

  void _precacheNext() {
    final next = _index + 1;
    if (next >= widget.paths.length) {
      return;
    }
    final url = context.read<CatalogImageUrls>().urlFor(widget.paths[next]);
    if (url == null) {
      return;
    }
    unawaited(
      precacheImage(
        CachedNetworkImageProvider(url),
        context,
        onError: (_, _) {
          // Precache is best-effort. CatalogImage already shows the empty
          // well if this URL later fails on screen.
        },
      ),
    );
  }
}

class _PageDots extends StatelessWidget {
  const _PageDots({required this.count, required this.index, super.key});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface.withValues(alpha: _dotPillOpacity),
        borderRadius: BorderRadius.circular(BosonRadii.full),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: BosonSpacing.md,
          vertical: BosonSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++) ...[
              if (i > 0) const SizedBox(width: BosonSpacing.xs),
              _Dot(active: i == index),
            ],
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final size = active ? _activeDotSize : _inactiveDotSize;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: active ? scheme.primary : scheme.outlineVariant,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
