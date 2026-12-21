import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_state.dart';
import 'package:boson/features/catalog/presentation/catalog_list_body.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Reloads the current catalog list and waits until refresh settles.
Future<void> refreshCatalogList(ProductListBloc bloc) async {
  if (!_canRefresh(bloc.state)) {
    return;
  }
  final startGeneration = _listGeneration(bloc.state);
  bloc.add(const ProductListRefreshRequested());
  await bloc.stream.firstWhere((state) {
    if (state is ProductListFailure) {
      return true;
    }
    final body = catalogListBody(state);
    // A superseded load-more can still emit the previous generation.
    // Refresh completion is a settled body from the new generation.
    return body != null &&
        !body.refreshing &&
        body.generation != startGeneration;
  });
}

bool _canRefresh(ProductListState state) {
  return state is ProductListLoaded ||
      state is ProductListEmpty ||
      state is ProductListLoadMoreFailure ||
      state is ProductListLoadingMore;
}

int? _listGeneration(ProductListState state) {
  return switch (state) {
    ProductListLoaded(:final generation) => generation,
    ProductListEmpty(:final generation) => generation,
    ProductListLoadingMore(:final generation) => generation,
    ProductListLoadMoreFailure(:final generation) => generation,
    _ => null,
  };
}

/// Retryable banner shown when pull-to-refresh fails and the list stays.
class CatalogRefreshFailureBanner extends StatelessWidget {
  /// Creates a banner that retries refresh.
  const CatalogRefreshFailureBanner({required this.onRetry, super.key});

  /// Sends [ProductListRefreshRequested] again.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.md,
        BosonSpacing.pageMargin,
        0,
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
                  l10n.catalogRefreshFailed,
                  style: type.bodySm.copyWith(color: scheme.onErrorContainer),
                ),
              ),
              TextButton(onPressed: onRetry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Empty catalog body that can still pull to refresh.
///
/// [RefreshIndicator] needs an always-scrollable vertical descendant.
class CatalogRefreshableEmpty extends StatelessWidget {
  /// Creates a refreshable empty view around [child].
  const CatalogRefreshableEmpty({
    required this.onRefresh,
    required this.child,
    this.refreshFailureBanner,
    super.key,
  });

  /// Pull-to-refresh callback.
  final Future<void> Function() onRefresh;

  /// Empty message, usually [CatalogFeedback].
  final Widget child;

  /// Optional banner kept above [child] after a failed refresh.
  final Widget? refreshFailureBanner;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ?refreshFailureBanner,
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.6,
            child: child,
          ),
        ],
      ),
    );
  }
}
