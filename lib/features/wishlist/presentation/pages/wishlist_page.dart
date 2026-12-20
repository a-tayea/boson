import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_event.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_empty.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_grid.dart';
import 'package:boson/features/wishlist/presentation/widgets/wishlist_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Root wishlist route. List state stays on the app-level [WishlistBloc].
///
/// Opening the page re-reads ordered ids and listings. A request that
/// arrives while the bloc is still [WishlistInitial] is ignored, so the
/// page asks again once that first load starts.
class WishlistPage extends StatefulWidget {
  /// Creates the wishlist screen.
  const WishlistPage({super.key});

  @override
  State<WishlistPage> createState() => _WishlistPageState();
}

class _WishlistPageState extends State<WishlistPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      _requestList();
    });
  }

  void _requestList() {
    final bloc = context.read<WishlistBloc>();
    if (bloc.state is WishlistInitial) {
      return;
    }
    bloc.add(const WishlistListRequested());
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocListener<WishlistBloc, WishlistState>(
          listenWhen: (previous, current) {
            return previous is WishlistInitial && current is! WishlistInitial;
          },
          listener: (context, state) => _requestList(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _WishlistHeader(onLeave: _leave),
              Expanded(
                child: BlocBuilder<WishlistBloc, WishlistState>(
                  builder: (context, state) {
                    return _WishlistBody(state: state, onRetry: _requestList);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WishlistHeader extends StatelessWidget {
  const _WishlistHeader({required this.onLeave});

  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.xs,
        BosonSpacing.xs,
        BosonSpacing.pageMargin,
        BosonSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: l10n.backToProfile,
            onPressed: onLeave,
            icon: const BackButtonIcon(),
          ),
          Expanded(
            child: Text(
              l10n.wishlist,
              textAlign: TextAlign.center,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
          ),
          const SizedBox.square(dimension: BosonSpacing.touchTarget),
        ],
      ),
    );
  }
}

class _WishlistBody extends StatelessWidget {
  const _WishlistBody({required this.state, required this.onRetry});

  final WishlistState state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return switch (state) {
      WishlistInitial() || WishlistLoading() => const WishlistSkeleton(),
      WishlistLoadFailure() => CatalogFeedback(
        title: l10n.couldNotLoadWishlist,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: onRetry,
      ),
      final WishlistReady ready => _ReadyWishlist(
        state: ready,
        onRetry: onRetry,
      ),
    };
  }
}

class _ReadyWishlist extends StatelessWidget {
  const _ReadyWishlist({required this.state, required this.onRetry});

  final WishlistReady state;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (state.listStatus == WishlistListStatus.failure) {
      return CatalogFeedback(
        title: l10n.couldNotLoadWishlist,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: onRetry,
      );
    }
    final products = state.displayedProducts;
    final waitingForFirstList =
        products.isEmpty &&
        (state.listStatus == WishlistListStatus.idle ||
            state.listStatus == WishlistListStatus.loading);
    if (waitingForFirstList) {
      return const WishlistSkeleton();
    }
    if (products.isEmpty) {
      return const WishlistEmpty();
    }
    final images = context.read<CatalogImageUrls>();
    return WishlistGrid(
      products: products,
      imageUrlFor: images.urlFor,
      onOpen: (id) => context.push('/product/$id'),
    );
  }
}
