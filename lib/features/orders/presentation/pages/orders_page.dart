import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/core/widgets/boson_feedback.dart';
import 'package:boson/core/widgets/boson_glyph.dart';
import 'package:boson/core/widgets/boson_header.dart';
import 'package:boson/core/widgets/boson_notice.dart';
import 'package:boson/core/widgets/price_text.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/order_display.dart';
import 'package:boson/features/orders/presentation/widgets/order_parts.dart';
import 'package:boson/features/orders/presentation/widgets/order_status_badge.dart';
import 'package:boson/features/orders/presentation/widgets/orders_skeleton.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Orders history. Loads only while `/orders` is the visible route.
///
/// The shell keeps this page alive, so an offstage load would replace
/// checkout state and drop the idempotency key.
class OrdersPage extends StatefulWidget {
  /// Creates the orders tab.
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  var _visibleLoadSent = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible =
        TickerMode.valuesOf(context).enabled &&
        GoRouter.of(context).state.uri.path == '/orders';
    if (!visible) {
      _visibleLoadSent = false;
      return;
    }
    if (_visibleLoadSent) {
      return;
    }
    _visibleLoadSent = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<OrderBloc>().add(const OrderListRequested());
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                BosonSpacing.pageMargin,
                BosonSpacing.lg,
                BosonSpacing.pageMargin,
                BosonSpacing.xs,
              ),
              child: BosonPageTitle(l10n.tabOrders),
            ),
            Expanded(
              child: BlocBuilder<OrderBloc, OrderState>(
                builder: (context, state) {
                  return switch (state) {
                    OrderListLoading() ||
                    OrderInitial() => const OrdersListSkeleton(),
                    OrderListFailure() => CatalogFeedback(
                      title: l10n.couldNotLoadOrders,
                      glyph: BosonGlyphs.alert,
                      actionLabel: l10n.retry,
                      onAction: () {
                        context.read<OrderBloc>().add(
                          const OrderListRequested(),
                        );
                      },
                    ),
                    OrderListReady(:final orders) when orders.isEmpty =>
                      _EmptyOrders(onRefresh: () => _refresh(context)),
                    OrderListReady() => _OrdersList(
                      orders: state.orders,
                      hasMore: state.hasMore,
                      generation: state.generation,
                      loadingMore: state.loadingMore,
                      loadMoreFailed: false,
                      onRefresh: () => _refresh(context),
                    ),
                    OrderListLoadMoreFailure() => _OrdersList(
                      orders: state.orders,
                      hasMore: state.hasMore,
                      generation: state.generation,
                      loadingMore: false,
                      loadMoreFailed: true,
                      onRefresh: () => _refresh(context),
                    ),
                    _ => const OrdersListSkeleton(),
                  };
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _refresh(BuildContext context) async {
    final bloc = context.read<OrderBloc>();
    bloc.add(const OrderListRefreshRequested());
    await bloc.stream.firstWhere((state) {
      return state is OrderListFailure ||
          state is OrderListLoadMoreFailure ||
          (state is OrderListReady && !state.refreshing);
    });
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({required this.onRefresh});

  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: Center(
              child: BosonFeedback(
                glyph: BosonGlyphs.receipt,
                title: l10n.noOrdersYet,
                body: l10n.noOrdersBody,
                actionLabel: l10n.startShopping,
                onAction: () => context.go('/'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersList extends StatefulWidget {
  const _OrdersList({
    required this.orders,
    required this.hasMore,
    required this.generation,
    required this.loadingMore,
    required this.loadMoreFailed,
    required this.onRefresh,
  });

  final List<Order> orders;
  final bool hasMore;
  final int generation;
  final bool loadingMore;
  final bool loadMoreFailed;
  final Future<void> Function() onRefresh;

  @override
  State<_OrdersList> createState() => _OrdersListState();
}

class _OrdersListState extends State<_OrdersList> {
  final _controller = ScrollController();
  (int, int)? _requested;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
    _scheduleShortCheck();
  }

  @override
  void didUpdateWidget(_OrdersList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.orders.length != widget.orders.length ||
        oldWidget.generation != widget.generation ||
        oldWidget.hasMore != widget.hasMore ||
        oldWidget.loadingMore != widget.loadingMore) {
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_controller.hasClients) {
        return;
      }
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
    if (position.extentAfter > 240) {
      return;
    }
    _requestIfNeeded();
  }

  void _requestIfNeeded() {
    if (!widget.hasMore || widget.loadingMore || widget.loadMoreFailed) {
      return;
    }
    final token = (widget.generation, widget.orders.length);
    if (token == _requested) {
      return;
    }
    _requested = token;
    context.read<OrderBloc>().add(const OrderListLoadMore());
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView.separated(
        controller: _controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          0,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        itemCount: widget.orders.length + 1,
        separatorBuilder: (_, index) => index < widget.orders.length - 1
            ? const Divider()
            : const SizedBox(height: BosonSpacing.md),
        itemBuilder: (context, index) {
          if (index < widget.orders.length) {
            return _OrderCard(order: widget.orders[index]);
          }
          if (widget.loadingMore) {
            return const OrdersLoadMoreSkeleton();
          }
          if (widget.loadMoreFailed) {
            return _LoadMoreError(
              onRetry: () {
                context.read<OrderBloc>().add(const OrderListLoadMore());
              },
            );
          }
          return const SizedBox.shrink();
        },
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final preview = orderPreviewItems(order);
    final overflow = orderPreviewOverflow(order);
    return InkWell(
      onTap: () => context.go('/orders/${order.id}'),
      borderRadius: BorderRadius.circular(BosonRadii.md),
      child: Padding(
        padding: const EdgeInsetsDirectional.symmetric(vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.orderNumberLabel(order.orderNumber),
                        style: type.titleMd.copyWith(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatOrderDate(order.createdAt),
                        style: type.caption.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: BosonSpacing.sm),
                OrderStatusBadge(status: order.status),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final item in preview) ...[
                  OrderThumbnail(
                    imageUrl: context.read<CatalogImageUrls>().urlFor(
                      item.imageSnapshot,
                    ),
                    extent: 60,
                  ),
                  const SizedBox(width: BosonSpacing.sm),
                ],
                if (overflow > 0)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(
                      start: BosonSpacing.xs,
                    ),
                    child: Text(
                      l10n.orderPreviewOverflow(overflow),
                      style: type.figuresSm.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                Expanded(
                  child: Text(
                    l10n.orderItemCount(orderUnitCount(order)),
                    textAlign: TextAlign.end,
                    style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: PriceText(
                    formatPiasters(order.totalPiasters),
                    style: type.priceMd.copyWith(color: scheme.onSurface),
                  ),
                ),
                Text(
                  l10n.viewDetails,
                  style: type.labelMd.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.secondary,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right, size: 18, color: scheme.secondary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LoadMoreError extends StatelessWidget {
  const _LoadMoreError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BosonNotice(
      kind: BosonNoticeKind.error,
      message: l10n.couldNotLoadMoreOrders,
      actionLabel: l10n.retry,
      onAction: onRetry,
    );
  }
}
