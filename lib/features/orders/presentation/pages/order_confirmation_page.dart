import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_system_bars.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/presentation/order_confirmation_cubit.dart';
import 'package:boson/features/orders/presentation/order_confirmation_state.dart';
import 'package:boson/features/orders/presentation/widgets/checkout_skeleton.dart';
import 'package:boson/features/orders/presentation/widgets/order_parts.dart';
import 'package:boson/features/orders/presentation/widgets/order_status_badge.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Order confirmation. The route owns [OrderConfirmationCubit].
class OrderConfirmationPage extends StatelessWidget {
  /// Creates the confirmation screen.
  const OrderConfirmationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<OrderConfirmationCubit, OrderConfirmationState>(
        builder: (context, state) {
          return switch (state) {
            OrderConfirmationLoading() => const SafeArea(
              child: CheckoutSkeleton(),
            ),
            OrderConfirmationNotFound() => SafeArea(
              child: CatalogFeedback(
                title: AppLocalizations.of(context).orderNotFound,
                glyph: BosonGlyphs.search,
              ),
            ),
            OrderConfirmationFailure() => SafeArea(
              child: CatalogFeedback(
                title: AppLocalizations.of(context).orderLoadFailed,
                glyph: BosonGlyphs.alert,
                actionLabel: AppLocalizations.of(context).retry,
                onAction: () {
                  context.read<OrderConfirmationCubit>().retry();
                },
              ),
            ),
            OrderConfirmationLoaded(:final order) => _LoadedOrder(order: order),
          };
        },
      ),
    );
  }
}

class _LoadedOrder extends StatelessWidget {
  const _LoadedOrder({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // The strip behind the status bar stays ink while the page scrolls.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: bosonStatusBarOnInk,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: BosonColors.primary,
            child: SizedBox(height: MediaQuery.paddingOf(context).top),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  _SuccessHeader(orderNumber: order.orderNumber),
                  Padding(
                    padding: const EdgeInsetsDirectional.fromSTEB(
                      BosonSpacing.pageMargin,
                      28,
                      BosonSpacing.pageMargin,
                      BosonSpacing.xl,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Details(order: order),
                        const SizedBox(height: BosonSpacing.section),
                        _Purchased(order: order),
                        const SizedBox(height: BosonSpacing.xl),
                        FilledButton(
                          onPressed: () => context.go('/orders/${order.id}'),
                          child: Text(l10n.viewOrder),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () => context.go('/'),
                          child: Text(l10n.continueShopping),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SuccessHeader extends StatelessWidget {
  const _SuccessHeader({required this.orderNumber});

  final int orderNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: BosonColors.primary,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(BosonRadii.sheet),
        ),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(24, 44, 24, 36),
        child: Column(
          children: [
            const BosonOrbit(
              size: 116,
              particleSize: 14,
              ringColor: BosonColors.orbitOnInk,
              particleColor: BosonColors.particleOnInk,
              child: BosonGlyph(
                BosonGlyphs.check,
                size: 46,
                strokeWidth: 2.5,
                color: BosonColors.onPrimary,
              ),
            ),
            const SizedBox(height: BosonSpacing.xl),
            Text(
              l10n.orderPlacedTitle,
              textAlign: TextAlign.center,
              style: type.displayLgMobile.copyWith(
                color: BosonColors.onPrimary,
              ),
            ),
            const SizedBox(height: BosonSpacing.sm),
            Text(
              l10n.orderPlacedBody,
              textAlign: TextAlign.center,
              style: type.bodyMd.copyWith(color: BosonColors.onInkVariant),
            ),
            const SizedBox(height: BosonSpacing.lg),
            Text(
              l10n.orderNumberLabel(orderNumber),
              textAlign: TextAlign.center,
              style: type.figuresSm.copyWith(
                fontWeight: FontWeight.w600,
                color: BosonColors.onPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderSectionTitle(l10n.confirmationDetails),
        const SizedBox(height: 14),
        _DetailRow(
          label: l10n.paymentMethod,
          value: order.paymentMethod == 'cod'
              ? l10n.cashOnDelivery
              : order.paymentMethod,
        ),
        const SizedBox(height: BosonSpacing.sm),
        _StatusRow(status: order.status),
        const SizedBox(height: BosonSpacing.lg),
        const Divider(),
        const SizedBox(height: BosonSpacing.lg),
        OrderAmountRow(label: l10n.subtotal, amount: order.subtotalPiasters),
        const SizedBox(height: BosonSpacing.sm),
        OrderAmountRow(
          label: l10n.shippingFee,
          amount: order.shippingFeePiasters,
        ),
        const SizedBox(height: BosonSpacing.md),
        OrderAmountRow(
          label: l10n.orderTotal,
          amount: order.totalPiasters,
          emphasize: true,
        ),
      ],
    );
  }
}

class _Purchased extends StatelessWidget {
  const _Purchased({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OrderSectionTitle(l10n.purchasedProducts),
        const SizedBox(height: 6),
        if (order.items.isEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              vertical: BosonSpacing.sm,
            ),
            child: Text(
              l10n.noOrderItems,
              style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
            ),
          )
        else
          for (final (index, item) in order.items.indexed) ...[
            if (index > 0) const Divider(),
            _PurchasedLine(item: item),
          ],
      ],
    );
  }
}

class _PurchasedLine extends StatelessWidget {
  const _PurchasedLine({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final parts = <String>[
      if (item.colorSnapshot != null && item.colorSnapshot!.isNotEmpty)
        item.colorSnapshot!,
      if (item.sizeSnapshot != null && item.sizeSnapshot!.isNotEmpty)
        item.sizeSnapshot!,
      l10n.lineQuantity(item.quantity),
    ];
    return OrderProductLine(
      imageUrl: context.read<CatalogImageUrls>().urlFor(item.imageSnapshot),
      name: item.nameSnapshot,
      meta: parts.join(' · '),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        Text(value, style: type.titleSm.copyWith(color: scheme.onSurface)),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            AppLocalizations.of(context).orderStatus,
            style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        OrderStatusBadge(status: status),
      ],
    );
  }
}
