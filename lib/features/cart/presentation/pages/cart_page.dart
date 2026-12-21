import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/cart/presentation/cart_display.dart';
import 'package:boson/features/cart/presentation/cart_failure_text.dart';
import 'package:boson/features/cart/presentation/widgets/cart_failure_banner.dart';
import 'package:boson/features/cart/presentation/widgets/cart_line_tile.dart';
import 'package:boson/features/cart/presentation/widgets/cart_skeleton.dart';
import 'package:boson/features/cart/presentation/widgets/cart_summary.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Guest or signed-in cart. Lines, banners, and holds all come from [CartBloc].
class CartPage extends StatelessWidget {
  /// Creates the cart screen.
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<CartBloc, CartState>(
          builder: (context, state) {
            return switch (state) {
              CartInitial() || CartLoading() => const CartSkeleton(),
              CartLoadFailure() => CatalogFeedback(
                title: AppLocalizations.of(context).cartLoadFailed,
                icon: Icons.error_outline,
                actionLabel: AppLocalizations.of(context).retry,
                onAction: () {
                  context.read<CartBloc>().add(const CartRetryRequested());
                },
              ),
              CartReady() => _ReadyCart(state: state),
            };
          },
        ),
      ),
    );
  }
}

class _ReadyCart extends StatelessWidget {
  const _ReadyCart({required this.state});

  final CartReady state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lines = state.displayed;
    final banner = cartBannerSpec(l10n, state);
    final editsEnabled = !cartEditsBlocked(state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CartHeader(count: displayedQuantityTotal(state)),
        if (banner != null)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              BosonSpacing.md,
              BosonSpacing.pageMargin,
              0,
            ),
            child: CartFailureBanner(
              message: banner.message,
              supporting: banner.supporting,
              isError: banner.isError,
              onRetry: banner.showRetry
                  ? () {
                      context.read<CartBloc>().add(const CartRetryRequested());
                    }
                  : null,
            ),
          ),
        if (lines.isEmpty)
          const Expanded(child: _CartEmpty())
        else
          Expanded(
            child: ListView(
              padding: const EdgeInsetsDirectional.fromSTEB(
                BosonSpacing.pageMargin,
                BosonSpacing.lg,
                BosonSpacing.pageMargin,
                BosonSpacing.xl,
              ),
              children: [
                for (final line in lines) ...[
                  CartLineTile(
                    key: ValueKey(line.variantId),
                    line: line,
                    editsEnabled: editsEnabled,
                  ),
                  const SizedBox(height: BosonSpacing.md),
                ],
                const SizedBox(height: BosonSpacing.sm),
                CartSummary(
                  subtotalPiasters: estimatedSubtotalPiasters(lines),
                  checkoutEnabled: editsEnabled,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CartHeader extends StatelessWidget {
  const _CartHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Material(
      color: scheme.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: BosonSpacing.pageMargin,
            vertical: BosonSpacing.md,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                l10n.tabCart,
                style: type.headlineSm.copyWith(color: scheme.onSurface),
              ),
              const SizedBox(width: BosonSpacing.sm),
              Text(
                l10n.cartItemCount(count),
                style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CartEmpty extends StatelessWidget {
  const _CartEmpty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(BosonSpacing.xxl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainer,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: 56,
                    child: Icon(
                      Icons.shopping_cart_outlined,
                      size: 28,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: BosonSpacing.lg),
                Text(
                  l10n.cartEmptyTitle,
                  textAlign: TextAlign.center,
                  style: type.headlineSm.copyWith(color: scheme.onSurface),
                ),
                const SizedBox(height: BosonSpacing.sm),
                Text(
                  l10n.cartEmptyBody,
                  textAlign: TextAlign.center,
                  style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
                ),
                const SizedBox(height: BosonSpacing.lg),
                FilledButton(
                  onPressed: () => context.go('/'),
                  child: Text(l10n.continueShopping),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
