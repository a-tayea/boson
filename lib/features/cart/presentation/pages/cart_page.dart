import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_header.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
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
                glyph: BosonGlyphs.alert,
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
            child: _CartLines(lines: lines, editsEnabled: editsEnabled),
          ),
      ],
    );
  }
}

class _CartLines extends StatelessWidget {
  const _CartLines({required this.lines, required this.editsEnabled});

  final List<CartLine> lines;
  final bool editsEnabled;

  @override
  Widget build(BuildContext context) {
    final summary = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.md,
        BosonSpacing.md,
        BosonSpacing.md,
        14,
      ),
      child: CartSummary(
        subtotalPiasters: estimatedSubtotalPiasters(lines),
        checkoutEnabled: editsEnabled,
      ),
    );
    final largeText = MediaQuery.textScalerOf(context).scale(10) > 13;
    return LayoutBuilder(
      builder: (context, constraints) {
        // On a short screen or with large text the summary would cover the
        // lines, so there it scrolls after them.
        final pinned = constraints.maxHeight >= 440 && !largeText;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                children: [
                  for (final (index, line) in lines.indexed) ...[
                    if (index > 0)
                      const Divider(
                        indent: BosonSpacing.pageMargin,
                        endIndent: BosonSpacing.pageMargin,
                      ),
                    Padding(
                      key: ValueKey(line.variantId),
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: BosonSpacing.pageMargin,
                      ),
                      child: CartLineTile(
                        line: line,
                        editsEnabled: editsEnabled,
                      ),
                    ),
                  ],
                  if (!pinned) summary,
                ],
              ),
            ),
            if (pinned) summary,
          ],
        );
      },
    );
  }
}

class _CartHeader extends StatelessWidget {
  const _CartHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
        BosonSpacing.pageMargin,
        BosonSpacing.xs,
      ),
      child: BosonPageTitle(l10n.tabCart, detail: l10n.cartItemCount(count)),
    );
  }
}

class _CartEmpty extends StatelessWidget {
  const _CartEmpty();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return CatalogFeedback(
      glyph: BosonGlyphs.cart,
      title: l10n.cartEmptyTitle,
      body: l10n.cartEmptyBody,
      actionLabel: l10n.continueShopping,
      onAction: () => context.go('/'),
    );
  }
}
