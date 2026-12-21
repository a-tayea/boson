import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/presentation/catalog_list_body.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// How close to the end, in logical pixels, a scroll must be before the
/// next page is requested.
///
/// The short-viewport check is separate. A scroll at offset zero does not
/// request, so a list that already fills the screen does not fetch again
/// until the user moves toward the end.
const _nearEndDistance = 240.0;

/// A scroll view that asks for the next page only when that page is needed.
///
/// One request is recorded for a generation and a row count. The same pair
/// is not asked again. A short list asks once after layout. If the next
/// page still does not overflow and [hasMore] is true, the new row count
/// allows one further request. [hasMore] false stops the chain.
class CatalogPagedView extends StatefulWidget {
  /// Creates a paged scroll view for [slivers].
  const CatalogPagedView({
    required this.slivers,
    required this.itemCount,
    required this.generation,
    required this.hasMore,
    required this.canRequest,
    required this.onLoadMore,
    required this.footer,
    this.onRetry,
    super.key,
  });

  /// Content above the footer. The grid is one of these slivers.
  final List<Widget> slivers;

  /// Rows currently shown. The request token includes this count.
  final int itemCount;

  /// Generation of the list. A new search or filter changes it.
  final int generation;

  /// False stops every automatic request.
  final bool hasMore;

  /// True only while the list is loaded and another page exists.
  final bool canRequest;

  /// Asks the bloc for the next page. Called at most once per token.
  final VoidCallback onLoadMore;

  /// Footer under [slivers].
  final CatalogPageFooter footer;

  /// Retries a failed next page. Unused unless [footer] failed.
  final VoidCallback? onRetry;

  @override
  State<CatalogPagedView> createState() => _CatalogPagedViewState();
}

class _CatalogPagedViewState extends State<CatalogPagedView> {
  final _controller = ScrollController();
  var _shortCheckScheduled = false;
  var _awaitingClients = false;
  (int, int)? _requested;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _scheduleShortCheck();
  }

  @override
  void didUpdateWidget(CatalogPagedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.itemCount != widget.itemCount ||
        oldWidget.generation != widget.generation ||
        oldWidget.canRequest != widget.canRequest ||
        oldWidget.hasMore != widget.hasMore) {
      _scheduleShortCheck();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    _controller.dispose();
    super.dispose();
  }

  void _scheduleShortCheck() {
    if (_shortCheckScheduled) {
      return;
    }
    _shortCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _shortCheckScheduled = false;
      if (!mounted) {
        return;
      }
      if (!_controller.hasClients) {
        if (_awaitingClients) {
          return;
        }
        _awaitingClients = true;
        _scheduleShortCheck();
        return;
      }
      _awaitingClients = false;
      if (_controller.position.maxScrollExtent > 0) {
        return;
      }
      _requestIfNeeded();
    });
  }

  void _onScroll() {
    if (!_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    if (position.maxScrollExtent <= 0 || position.pixels <= 0) {
      return;
    }
    if (position.extentAfter > _nearEndDistance) {
      return;
    }
    _requestIfNeeded();
  }

  void _requestIfNeeded() {
    if (!widget.canRequest || !widget.hasMore) {
      return;
    }
    final token = (widget.generation, widget.itemCount);
    if (token == _requested) {
      return;
    }
    _requested = token;
    widget.onLoadMore();
  }

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      controller: _controller,
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        ...widget.slivers,
        if (widget.footer == CatalogPageFooter.loading)
          const SliverToBoxAdapter(child: CatalogLoadMoreSkeleton()),
        if (widget.footer == CatalogPageFooter.failed)
          SliverToBoxAdapter(child: _LoadMoreError(onRetry: widget.onRetry)),
      ],
    );
  }
}

class _LoadMoreError extends StatelessWidget {
  const _LoadMoreError({required this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final retry = onRetry;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.md,
        BosonSpacing.pageMargin,
        BosonSpacing.xl,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(BosonRadii.md),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Row(
            children: [
              Icon(Icons.error_outline, color: scheme.error),
              const SizedBox(width: BosonSpacing.sm),
              Expanded(
                child: Text(
                  l10n.couldNotLoadMore,
                  style: type.bodySm.copyWith(color: scheme.onErrorContainer),
                ),
              ),
              if (retry != null)
                TextButton(onPressed: retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
    );
  }
}
