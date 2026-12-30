import 'package:boson/core/error/failure.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_header.dart';
import 'package:boson/core/widgets/boson_notice.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/domain/entities/order_item.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/order_display.dart';
import 'package:boson/features/orders/presentation/widgets/order_parts.dart';
import 'package:boson/features/orders/presentation/widgets/order_progress_track.dart';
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
                      glyph: BosonGlyphs.search,
                    ),
                    OrderDetailsFailure() => CatalogFeedback(
                      title: l10n.orderLoadFailed,
                      glyph: BosonGlyphs.alert,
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
    return BosonBackBar(
      tooltip: AppLocalizations.of(context).backToOrders,
      title: title,
      onBack: () => context.go('/orders'),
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
          _Summary(order: order),
          const SizedBox(height: BosonSpacing.section),
          _Lines(order: order),
          const SizedBox(height: BosonSpacing.section),
          _Breakdown(order: order),
          const SizedBox(height: BosonSpacing.section),
          _Delivery(order: order),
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
            const SizedBox(height: BosonSpacing.xl),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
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
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
              ),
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

class _Summary extends StatelessWidget {
  const _Summary({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final progress = orderProgressIndex(order.status);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: BosonSpacing.md,
          runSpacing: BosonSpacing.xs,
          children: [
            Text(
              l10n.orderNumberLabel(order.orderNumber),
              style: type.headlineLg.copyWith(
                fontSize: 28,
                color: scheme.onSurface,
              ),
            ),
            OrderStatusBadge(status: order.status),
          ],
        ),
        const SizedBox(height: BosonSpacing.xs),
        Text(
          l10n.orderPlacedOn(
            formatOrderDate(order.createdAt),
            orderUnitCount(order),
          ),
          style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: BosonSpacing.xl),
        if (progress == null)
          Text(
            l10n.orderCancelledNotice,
            style: type.bodyMd.copyWith(color: scheme.onSurface),
          )
        else
          OrderProgressTrack(current: progress),
      ],
    );
  }
}

class _Lines extends StatelessWidget {
  const _Lines({required this.order});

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
            _DetailsLine(item: item),
          ],
      ],
    );
  }
}

class _DetailsLine extends StatelessWidget {
  const _DetailsLine({required this.item});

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
      unitPrice: formatPiasters(item.unitPricePiasters),
      amount: formatPiasters(item.unitPricePiasters * item.quantity),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(BosonRadii.stage),
      ),
      child: Padding(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          children: [
            OrderAmountRow(
              label: l10n.subtotal,
              amount: order.subtotalPiasters,
            ),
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
            const SizedBox(height: BosonSpacing.lg),
            Row(
              children: [
                Icon(
                  Icons.payments_outlined,
                  size: 22,
                  color: scheme.onSurface,
                ),
                const SizedBox(width: BosonSpacing.md),
                Expanded(
                  child: Text(
                    l10n.cashOnDelivery,
                    style: BosonTypeScale.of(context).titleSm
                        .copyWith(color: scheme.onSurface),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Delivery extends StatelessWidget {
  const _Delivery({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final name = order.fullNameSnapshot;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OrderSectionTitle(l10n.deliveryInformation),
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
        Text(order.city, style: type.bodyMd.copyWith(color: scheme.onSurface)),
        if (order.area != null && order.area!.isNotEmpty)
          Text(
            order.area!,
            style: type.bodyMd.copyWith(color: scheme.onSurface),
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
    return BosonNotice(
      kind: BosonNoticeKind.error,
      message: failure is ValidationFailure
          ? l10n.cannotCancelOrder
          : l10n.orderCancelFailed,
      actionLabel: l10n.retry,
      onAction: onRetry,
    );
  }
}
