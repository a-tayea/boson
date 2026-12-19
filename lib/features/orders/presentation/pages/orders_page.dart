import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/orders/domain/entities/order.dart';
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
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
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
                BosonSpacing.md,
              ),
              child: Text(
                l10n.tabOrders,
                style: type.headlineSm.copyWith(color: scheme.onSurface),
              ),
            ),
            Expanded(
              child: BlocBuilder<OrderBloc, OrderState>(
                builder: (context, state) {
                  return switch (state) {
                    OrderListLoading() ||
                    OrderInitial() => const OrdersListSkeleton(),
                    OrderListFailure() => CatalogFeedback(
                      title: l10n.couldNotLoadOrders,
                      icon: Icons.error_outline,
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
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.6,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CatalogFeedback(
                  title: l10n.noOrdersYet,
                  icon: Icons.receipt_long,
                  actionLabel: l10n.startShopping,
                  onAction: () => context.go('/'),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: BosonSpacing.xl,
                  ),
                  child: Text(
                    l10n.noOrdersBody,
                    textAlign: TextAlign.center,
                    style: BosonTypeScale.of(context).bodyMd.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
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
        separatorBuilder: (_, _) => const SizedBox(height: BosonSpacing.md),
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
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.go('/orders/${order.id}'),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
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
                          style: type.titleSm.copyWith(color: scheme.onSurface),
                        ),
                        Text(
                          formatOrderDate(order.createdAt),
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
              const SizedBox(height: BosonSpacing.md),
              Row(
                children: [
                  for (final item in preview) ...[
                    SizedBox.square(
                      dimension: 48,
                      child: CatalogImage(
                        url: context.read<CatalogImageUrls>().urlFor(
                          item.imageSnapshot,
                        ),
                      ),
                    ),
                    const SizedBox(width: BosonSpacing.sm),
                  ],
                  if (overflow > 0)
                    SizedBox.square(
                      dimension: 48,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(BosonRadii.xs),
                        ),
                        child: Center(
                          child: Text(
                            l10n.orderPreviewOverflow(overflow),
                            style: type.monoSm.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const Spacer(),
                  Text(
                    l10n.orderItemCount(orderUnitCount(order)),
                    style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: BosonSpacing.md),
              const Divider(height: 1),
              const SizedBox(height: BosonSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      formatPiasters(order.totalPiasters),
                      style: type.priceMd.copyWith(color: scheme.onSurface),
                    ),
                  ),
                  Text(
                    l10n.viewDetails,
                    style: type.labelMd.copyWith(color: scheme.primary),
                  ),
                  Icon(Icons.chevron_right, color: scheme.primary),
                ],
              ),
            ],
          ),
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
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    return DecoratedBox(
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
                l10n.couldNotLoadMoreOrders,
                style: type.bodySm.copyWith(color: scheme.onErrorContainer),
              ),
            ),
            TextButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      ),
    );
  }
}
