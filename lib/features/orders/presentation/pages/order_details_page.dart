import 'package:boson/core/error/failure.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/order_display.dart';
import 'package:boson/features/orders/presentation/widgets/order_status_badge.dart';
import 'package:boson/features/orders/presentation/widgets/orders_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Order details. The route id is the order uuid.
class OrderDetailsPage extends StatefulWidget {
  /// Creates details for [orderId].
  const OrderDetailsPage({required this.orderId, super.key});

  /// Order uuid from the route.
  final String orderId;

  @override
  State<OrderDetailsPage> createState() => _OrderDetailsPageState();
}

class _OrderDetailsPageState extends State<OrderDetailsPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<OrderBloc>().add(OrderDetailsRequested(widget.orderId));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _DetailsHeader(title: l10n.orderDetails),
            Expanded(
              child: BlocBuilder<OrderBloc, OrderState>(
                builder: (context, state) {
                  return switch (state) {
                    OrderDetailsLoading() ||
                    OrderInitial() => const SingleChildScrollView(
                      child: OrderDetailsSkeleton(),
                    ),
                    OrderDetailsNotFound() => CatalogFeedback(
                      title: l10n.orderNotFound,
                      icon: Icons.search_off,
                    ),
                    OrderDetailsFailure() => CatalogFeedback(
                      title: l10n.orderLoadFailed,
                      icon: Icons.error_outline,
                      actionLabel: l10n.retry,
                      onAction: () {
                        context.read<OrderBloc>().add(
                          OrderDetailsRequested(widget.orderId),
                        );
                      },
                    ),
                    OrderDetailsReady() => _LoadedDetails(state: state),
                    _ => const SingleChildScrollView(
                      child: OrderDetailsSkeleton(),
                    ),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailsHeader extends StatelessWidget {
  const _DetailsHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        IconButton(
          tooltip: l10n.backToOrders,
          onPressed: () => context.go('/orders'),
          icon: const BackButtonIcon(),
        ),
        Expanded(
          child: Text(
            title,
            style: type.titleMd.copyWith(color: scheme.onSurface),
          ),
        ),
      ],
    );
  }
}

class _LoadedDetails extends StatelessWidget {
  const _LoadedDetails({required this.state});

  final OrderDetailsReady state;

  @override
  Widget build(BuildContext context) {
    final order = state.order;
    return RefreshIndicator(
      onRefresh: () => _refresh(context),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.md,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        children: [
          _SummaryCard(order: order),
          const SizedBox(height: BosonSpacing.lg),
          _LinesCard(order: order),
          const SizedBox(height: BosonSpacing.lg),
          _BreakdownCard(order: order),
          const SizedBox(height: BosonSpacing.lg),
          _DeliveryCard(order: order),
          if (state.cancelFailure != null) ...[
            const SizedBox(height: BosonSpacing.lg),
            _CancelBanner(
              failure: state.cancelFailure!,
              onRetry: order.status == 'pending' && !state.cancelling
                  ? () => _confirmCancel(context, order)
                  : null,
            ),
          ],
          if (order.status == 'pending') ...[
            const SizedBox(height: BosonSpacing.lg),
            OutlinedButton(
              onPressed: state.cancelling
                  ? null
                  : () => _confirmCancel(context, order),
              child: state.cancelling
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(AppLocalizations.of(context).cancelOrder),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<OrderBloc>();
    bloc.add(const OrderDetailsRefreshRequested());
    await bloc.stream.firstWhere((next) {
      return next is OrderDetailsFailure ||
          next is OrderDetailsNotFound ||
          (next is OrderDetailsReady && !next.refreshing && !next.cancelling);
    });
  }

  Future<void> _confirmCancel(BuildContext context, Order order) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(l10n.cancelOrder),
          content: Text(l10n.cancelOrderBody(order.orderNumber)),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.keepOrder),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(l10n.cancelOrder),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !context.mounted) {
      return;
    }
    context.read<OrderBloc>().add(OrderCancelRequested(order.id));
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final progress = orderProgressIndex(order.status);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.orderNumberLabel(order.orderNumber),
                        style: type.titleMd.copyWith(color: scheme.onSurface),
                      ),
                      Text(
                        l10n.orderPlacedOn(
                          formatOrderDate(order.createdAt),
                          orderUnitCount(order),
                        ),
                        style: type.bodySm.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                OrderStatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: BosonSpacing.lg),
            if (progress == null)
              Text(
                l10n.orderCancelledNotice,
                style: type.bodyMd.copyWith(color: scheme.onErrorContainer),
              )
            else
              _ProgressTrack(current: progress),
          ],
        ),
      ),
    );
  }
}

class _ProgressTrack extends StatelessWidget {
  const _ProgressTrack({required this.current});

  final int current;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final labels = [
      l10n.orderStatusPending,
      l10n.orderStatusConfirmed,
      l10n.orderStatusShipped,
      l10n.orderStatusDelivered,
    ];
    return Semantics(
      label: l10n.orderProgress,
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            if (index > 0) const SizedBox(width: BosonSpacing.xs),
            Expanded(
              child: Column(
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: index <= current
                          ? scheme.primary
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const SizedBox(height: 6, width: double.infinity),
                  ),
                  const SizedBox(height: BosonSpacing.xs),
                  Text(
                    labels[index],
                    textAlign: TextAlign.center,
                    style: (index == current ? type.labelSm : type.caption)
                        .copyWith(
                          color: index <= current
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LinesCard extends StatelessWidget {
  const _LinesCard({required this.order});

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
                _DetailsLine(item: item),
                const SizedBox(height: BosonSpacing.md),
              ],
          ],
        ),
      ),
    );
  }
}

class _DetailsLine extends StatelessWidget {
  const _DetailsLine({required this.item});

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
              Text(
                formatPiasters(item.unitPricePiasters),
                style: type.monoSm.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
        Text(
          formatPiasters(item.unitPricePiasters * item.quantity),
          style: type.monoMd.copyWith(color: scheme.onSurface),
        ),
      ],
    );
  }
}

class _BreakdownCard extends StatelessWidget {
  const _BreakdownCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          children: [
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
            const SizedBox(height: BosonSpacing.md),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                l10n.cashOnDelivery,
                style: BosonTypeScale.of(context).titleSm
                    .copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final name = order.fullNameSnapshot;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.deliveryInformation,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            if (name != null && name.isNotEmpty)
              Text(name, style: type.bodyMd.copyWith(color: scheme.onSurface)),
            Text(
              order.phoneSnapshot,
              style: type.bodyMd.copyWith(color: scheme.onSurface),
            ),
            Text(
              order.addressLine,
              style: type.bodyMd.copyWith(color: scheme.onSurface),
            ),
            Text(
              order.city,
              style: type.bodyMd.copyWith(color: scheme.onSurface),
            ),
            if (order.area != null && order.area!.isNotEmpty)
              Text(
                order.area!,
                style: type.bodyMd.copyWith(color: scheme.onSurface),
              ),
          ],
        ),
      ),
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

class _CancelBanner extends StatelessWidget {
  const _CancelBanner({required this.failure, this.onRetry});

  final Failure failure;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final text = failure is ValidationFailure
        ? l10n.cannotCancelOrder
        : l10n.orderCancelFailed;
    final retry = onRetry;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(BosonRadii.md),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
        child: Row(
          children: [
            Expanded(
              child: Text(
                text,
                style: type.bodyMd.copyWith(color: scheme.onErrorContainer),
              ),
            ),
            if (retry != null)
              TextButton(onPressed: retry, child: Text(l10n.retry)),
          ],
        ),
      ),
    );
  }
}
