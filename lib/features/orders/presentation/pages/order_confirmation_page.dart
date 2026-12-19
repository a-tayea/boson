import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/presentation/order_confirmation_cubit.dart';
import 'package:boson/features/orders/presentation/order_confirmation_state.dart';
import 'package:boson/features/orders/presentation/widgets/checkout_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Order confirmation. The route owns [OrderConfirmationCubit].
class OrderConfirmationPage extends StatelessWidget {
  /// Creates the confirmation screen.
  const OrderConfirmationPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<OrderConfirmationCubit, OrderConfirmationState>(
          builder: (context, state) {
            return switch (state) {
              OrderConfirmationLoading() => const CheckoutSkeleton(),
              OrderConfirmationNotFound() => CatalogFeedback(
                title: AppLocalizations.of(context).orderNotFound,
                icon: Icons.search_off,
              ),
              OrderConfirmationFailure() => CatalogFeedback(
                title: AppLocalizations.of(context).orderLoadFailed,
                icon: Icons.error_outline,
                actionLabel: AppLocalizations.of(context).retry,
                onAction: () {
                  context.read<OrderConfirmationCubit>().retry();
                },
              ),
              OrderConfirmationLoaded(:final order) => _LoadedOrder(
                order: order,
              ),
            };
          },
        ),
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
    return ListView(
      padding: const EdgeInsetsDirectional.fromSTEB(
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
        BosonSpacing.pageMargin,
        BosonSpacing.lg,
      ),
      children: [
        _SuccessCard(orderNumber: order.orderNumber),
        const SizedBox(height: BosonSpacing.lg),
        _DetailsCard(order: order),
        const SizedBox(height: BosonSpacing.lg),
        _PurchasedCard(order: order),
        const SizedBox(height: BosonSpacing.lg),
        FilledButton(
          onPressed: () => context.go('/orders/${order.id}'),
          child: Text(l10n.viewOrder),
        ),
        const SizedBox(height: BosonSpacing.sm),
        OutlinedButton(
          onPressed: () => context.go('/'),
          child: Text(l10n.continueShopping),
        ),
      ],
    );
  }
}

class _SuccessCard extends StatelessWidget {
  const _SuccessCard({required this.orderNumber});

  final int orderNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    final type = BosonTypeScale.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.xl),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: status.successContainer,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 80,
                child: Icon(
                  Icons.check_circle,
                  size: 32,
                  color: status.success,
                ),
              ),
            ),
            const SizedBox(height: BosonSpacing.lg),
            Text(
              l10n.orderPlacedTitle,
              textAlign: TextAlign.center,
              style: type.headlineMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.sm),
            Text(
              l10n.orderPlacedBody,
              textAlign: TextAlign.center,
              style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: BosonSpacing.lg),
            DecoratedBox(
              decoration: BoxDecoration(
                color: scheme.surfaceContainer,
                borderRadius: const BorderRadius.all(Radius.circular(999)),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: BosonSpacing.md,
                  vertical: BosonSpacing.xs,
                ),
                child: Text(
                  l10n.orderNumberLabel(orderNumber),
                  style: type.monoSm.copyWith(color: scheme.onSurface),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.confirmationDetails,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            _DetailRow(
              label: l10n.paymentMethod,
              value: order.paymentMethod == 'cod'
                  ? l10n.cashOnDelivery
                  : order.paymentMethod,
            ),
            const SizedBox(height: BosonSpacing.sm),
            _StatusRow(status: order.status),
            const SizedBox(height: BosonSpacing.md),
            _AmountRow(label: l10n.subtotal, amount: order.subtotalPiasters),
            const SizedBox(height: BosonSpacing.sm),
            _AmountRow(
              label: l10n.shippingFee,
              amount: order.shippingFeePiasters,
            ),
            const SizedBox(height: BosonSpacing.sm),
            _AmountRow(
              label: l10n.orderTotal,
              amount: order.totalPiasters,
              emphasize: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchasedCard extends StatelessWidget {
  const _PurchasedCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.purchasedProducts,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            if (order.items.isEmpty)
              Text(
                l10n.noOrderItems,
                style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              for (final item in order.items) ...[
                _PurchasedLine(item: item),
                const SizedBox(height: BosonSpacing.md),
              ],
          ],
        ),
      ),
    );
  }
}

class _PurchasedLine extends StatelessWidget {
  const _PurchasedLine({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final l10n = AppLocalizations.of(context);
    final parts = <String>[
      if (item.colorSnapshot != null && item.colorSnapshot!.isNotEmpty)
        item.colorSnapshot!,
      if (item.sizeSnapshot != null && item.sizeSnapshot!.isNotEmpty)
        item.sizeSnapshot!,
      l10n.lineQuantity(item.quantity),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 56,
          child: CatalogImage(
            url: context.read<CatalogImageUrls>().urlFor(item.imageSnapshot),
          ),
        ),
        const SizedBox(width: BosonSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.nameSnapshot,
                style: type.titleSm.copyWith(color: scheme.onSurface),
              ),
              Text(
                parts.join(' · '),
                style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ],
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
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final statusColors = BosonStatusColors.of(context);
    final type = BosonTypeScale.of(context);
    final (background, foreground, label) = switch (status) {
      'pending' => (
        statusColors.warningContainer,
        statusColors.onWarningContainer,
        l10n.orderStatusPending,
      ),
      'confirmed' => (
        statusColors.infoContainer,
        statusColors.onInfoContainer,
        l10n.orderStatusConfirmed,
      ),
      'shipped' => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        l10n.orderStatusShipped,
      ),
      'delivered' => (
        statusColors.successContainer,
        statusColors.onSuccessContainer,
        l10n.orderStatusDelivered,
      ),
      'cancelled' => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        l10n.orderStatusCancelled,
      ),
      _ => (scheme.surfaceContainer, scheme.onSurfaceVariant, status),
    };
    return Row(
      children: [
        Expanded(
          child: Text(
            l10n.orderStatus,
            style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: background,
            borderRadius: const BorderRadius.all(Radius.circular(999)),
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: BosonSpacing.sm,
              vertical: BosonSpacing.xs,
            ),
            child: Text(label, style: type.labelSm.copyWith(color: foreground)),
          ),
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.label,
    required this.amount,
    this.emphasize = false,
  });

  final String label;
  final int amount;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: (emphasize ? type.titleMd : type.bodyMd).copyWith(
              color: emphasize ? scheme.onSurface : scheme.onSurfaceVariant,
            ),
          ),
        ),
        Text(
          formatPiasters(amount),
          style: (emphasize ? type.priceMd : type.monoMd).copyWith(
            color: emphasize ? scheme.primary : scheme.onSurface,
          ),
        ),
      ],
    );
  }
}
