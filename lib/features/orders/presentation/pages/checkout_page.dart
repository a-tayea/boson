import 'package:boson/core/error/failure.dart';
import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_status_colors.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/utils/money.dart';
import 'package:boson/features/cart/domain/entities/cart_line.dart';
import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/bloc/cart_event.dart';
import 'package:boson/features/cart/presentation/bloc/cart_state.dart';
import 'package:boson/features/cart/presentation/cart_display.dart';
import 'package:boson/features/catalog/presentation/catalog_image_urls.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_feedback.dart';
import 'package:boson/features/catalog/presentation/widgets/catalog_image.dart';
import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/presentation/bloc/order_bloc.dart';
import 'package:boson/features/orders/presentation/bloc/order_event.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/orders/presentation/checkout_messages.dart';
import 'package:boson/features/orders/presentation/checkout_session.dart';
import 'package:boson/features/orders/presentation/widgets/checkout_banner.dart';
import 'package:boson/features/orders/presentation/widgets/checkout_skeleton.dart';
import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';
import 'package:boson/features/profile/presentation/profile_cubit.dart';
import 'package:boson/features/profile/presentation/profile_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Checkout. Cart lines, delivery fields, and the server total stay in
/// their own holders. This page only composes them and places the order.
class CheckoutPage extends StatefulWidget {
  /// Creates the checkout screen.
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _city = TextEditingController();
  final _area = TextEditingController();

  OrderBloc? _orderBloc;
  var _prefilled = false;
  var _showFieldErrors = false;
  var _submitLock = false;
  var _reloadTotalAfterCart = false;
  var _priceChanged = false;
  var _armedAuthCartWait = false;
  var _awaitingAuthCartSettlement = false;
  var _awaitingFreshTotalAfterSettlement = false;
  var _sawLoadingAfterSettlementReload = false;

  @override
  void initState() {
    super.initState();
    _phone.addListener(_onEdited);
    _address.addListener(_onEdited);
    _city.addListener(_onEdited);
    _area.addListener(_onEdited);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      context.read<OrderBloc>().add(const OrderCheckoutOpened());
      _syncAuthCartSettlement(context.read<CartBloc>().state);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _orderBloc = context.read<OrderBloc>();
    final profile = context.read<ProfileCubit>().state;
    if (profile is ProfileLoaded) {
      _prefill(profile.profile);
    }
    _syncAuthCartSettlement(context.read<CartBloc>().state);
  }

  @override
  void dispose() {
    _orderBloc?.add(const OrderCheckoutClosed());
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _area.dispose();
    super.dispose();
  }

  void _onEdited() {
    if (mounted) {
      setState(() {});
    }
  }

  void _prefill(Profile profile) {
    if (_prefilled) {
      return;
    }
    _prefilled = true;
    _phone.text = profile.phone ?? '';
    _address.text = profile.addressLine ?? '';
    _city.text = profile.city ?? '';
    _area.text = profile.area ?? '';
  }

  void _onOrder(BuildContext context, OrderState state) {
    _noteSettlementTotal(state);
    if (state is! OrderInitial && state is! OrderPlaceSuccess) {
      _syncAuthCartSettlement(context.read<CartBloc>().state);
    }
    if (state is OrderPlaceSuccess) {
      _reloadCartIfSettled();
      context.go('/order-confirmation/${state.orderId}');
      return;
    }
    if (state is OrderPlacing) {
      setState(() => _priceChanged = false);
    }
    if (state is! OrderPlaceFailure) {
      return;
    }
    if (state.failure is PriceChangedFailure) {
      setState(() => _priceChanged = true);
    }
    if (!state.reloadCart) {
      return;
    }
    _reloadTotalAfterCart = state.reloadTotal;
    _reloadCartIfSettled();
  }

  void _onCart(BuildContext context, CartState state) {
    _syncAuthCartSettlement(state);
  }

  /// Reloads the signed-in cart after place, and only once it is settled.
  ///
  /// A load during merge would otherwise race auth entry. [CartBloc] also
  /// ignores that event while merge or persist flush is in flight.
  void _reloadCartIfSettled() {
    if (!checkoutCartSettled(context.read<CartBloc>().state)) {
      return;
    }
    context.read<CartBloc>().add(const CartLoadRequested());
  }

  /// Arms the auth-cart wait once, then reloads the total at most once.
  ///
  /// [build] never calls this. The first-frame callback runs it after
  /// [OrderCheckoutOpened] so a reload is not dropped before the key exists.
  void _syncAuthCartSettlement(CartState cart) {
    if (!_armedAuthCartWait) {
      _armedAuthCartWait = true;
      _awaitingAuthCartSettlement = !checkoutCartSettled(cart);
    }
    if (context.read<OrderBloc>().state is OrderInitial) {
      return;
    }
    switch (checkoutCartTotalReload(
      cartSettled: checkoutCartSettled(cart),
      awaitingAuthCartSettlement: _awaitingAuthCartSettlement,
      reloadTotalAfterCart: _reloadTotalAfterCart,
    )) {
      case CheckoutCartTotalReload.none:
        return;
      case CheckoutCartTotalReload.placeFailure:
        _reloadTotalAfterCart = false;
        _awaitingAuthCartSettlement = false;
        context.read<OrderBloc>().add(const OrderTotalReloadRequested());
      case CheckoutCartTotalReload.postSettlement:
        _awaitingAuthCartSettlement = false;
        _awaitingFreshTotalAfterSettlement = true;
        // Opening OrderCheckoutOpened may still be loading. Only a later
        // OrderCheckoutLoading belongs to this post-settlement reload.
        _sawLoadingAfterSettlementReload = false;
        _scheduleRebuild();
        context.read<OrderBloc>().add(const OrderTotalReloadRequested());
    }
  }

  /// Keeps the pre-merge total hidden until the post-settlement load finishes.
  void _noteSettlementTotal(OrderState state) {
    if (!_awaitingFreshTotalAfterSettlement) {
      return;
    }
    if (state is OrderCheckoutLoading) {
      _sawLoadingAfterSettlementReload = true;
      return;
    }
    if (!_sawLoadingAfterSettlementReload) {
      return;
    }
    if (state is OrderCheckoutReady || state is OrderCheckoutLoadFailure) {
      _awaitingFreshTotalAfterSettlement = false;
      _sawLoadingAfterSettlementReload = false;
      _scheduleRebuild();
    }
  }

  void _scheduleRebuild() {
    if (!mounted) {
      return;
    }
    final phase = WidgetsBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      setState(() {});
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  void _onProfile(BuildContext context, ProfileState state) {
    if (state is ProfileLoaded) {
      _prefill(state.profile);
    }
  }

  Future<void> _place(Profile? saved) async {
    if (_submitLock) {
      return;
    }
    setState(() => _submitLock = true);
    final form = _formKey.currentState;
    if (form == null || !form.validate()) {
      setState(() {
        _showFieldErrors = true;
        _submitLock = false;
      });
      return;
    }
    if (!deliveryMatchesSavedProfile(
      profile: saved,
      phone: _phone.text,
      addressLine: _address.text,
      city: _city.text,
      area: _area.text,
    )) {
      final result = await context.read<ProfileCubit>().saveDelivery(
        phone: _phone.text,
        addressLine: _address.text,
        city: _city.text,
        area: _area.text,
      );
      if (!mounted) {
        return;
      }
      if (result is Err<Profile>) {
        setState(() => _submitLock = false);
        return;
      }
    }
    final total = checkoutDisplayedTotal(context.read<OrderBloc>().state);
    if (!mounted || total == null) {
      setState(() => _submitLock = false);
      return;
    }
    context.read<OrderBloc>().add(OrderPlaceRequested(total.total));
    setState(() => _submitLock = false);
  }

  void _retry(CartTotal? total) {
    context.read<OrderBloc>().add(OrderPlaceRequested(total?.total ?? 0));
  }

  void _leave() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/cart');
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<OrderBloc, OrderState>(listener: _onOrder),
        BlocListener<CartBloc, CartState>(listener: _onCart),
        BlocListener<ProfileCubit, ProfileState>(listener: _onProfile),
      ],
      child: BlocBuilder<OrderBloc, OrderState>(
        builder: (context, orderState) {
          final canLeave = checkoutLeaveAllowed(orderState);
          return PopScope(
            canPop: canLeave,
            child: Scaffold(
              body: SafeArea(
                child: BlocBuilder<CartBloc, CartState>(
                  builder: (context, cartState) {
                    return BlocBuilder<ProfileCubit, ProfileState>(
                      builder: (context, profileState) {
                        return _CheckoutBody(
                          orderState: orderState,
                          cartState: cartState,
                          profileState: profileState,
                          formKey: _formKey,
                          phone: _phone,
                          address: _address,
                          city: _city,
                          area: _area,
                          showFieldErrors: _showFieldErrors,
                          submitLock: _submitLock,
                          priceChanged: _priceChanged,
                          awaitingFreshTotal:
                              _awaitingFreshTotalAfterSettlement,
                          canLeave: canLeave,
                          onLeave: _leave,
                          onPlace: () => _place(_savedProfile(profileState)),
                          onRetry: () =>
                              _retry(checkoutDisplayedTotal(orderState)),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Profile? _savedProfile(ProfileState state) {
  return switch (state) {
    ProfileLoaded(:final profile) => profile,
    ProfileSaving(:final profile) => profile,
    ProfileSaveFailure(:final profile) => profile,
    _ => null,
  };
}

class _CheckoutBody extends StatelessWidget {
  const _CheckoutBody({
    required this.orderState,
    required this.cartState,
    required this.profileState,
    required this.formKey,
    required this.phone,
    required this.address,
    required this.city,
    required this.area,
    required this.showFieldErrors,
    required this.submitLock,
    required this.priceChanged,
    required this.awaitingFreshTotal,
    required this.canLeave,
    required this.onLeave,
    required this.onPlace,
    required this.onRetry,
  });

  final OrderState orderState;
  final CartState cartState;
  final ProfileState profileState;
  final GlobalKey<FormState> formKey;
  final TextEditingController phone;
  final TextEditingController address;
  final TextEditingController city;
  final TextEditingController area;
  final bool showFieldErrors;
  final bool submitLock;
  final bool priceChanged;
  final bool awaitingFreshTotal;
  final bool canLeave;
  final VoidCallback onLeave;
  final VoidCallback onPlace;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final header = _CheckoutHeader(canLeave: canLeave, onLeave: onLeave);
    final feedback = _blockingFeedback(context);
    if (feedback != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(child: feedback),
        ],
      );
    }
    final total = checkoutDisplayedTotal(orderState);
    final cart = cartState;
    if (_stillLoading ||
        awaitingFreshTotal ||
        total == null ||
        cart is! CartReady ||
        !checkoutCartSettled(cart)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          const Expanded(child: CheckoutSkeleton()),
        ],
      );
    }
    if (cart.displayed.isEmpty && !checkoutUncertain(orderState)) {
      final l10n = AppLocalizations.of(context);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(
            child: CatalogFeedback(
              title: l10n.checkoutCartEmpty,
              icon: Icons.shopping_cart_outlined,
              actionLabel: l10n.backToCart,
              onAction: () => context.go('/cart'),
            ),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        Expanded(child: _form(context, total, cart.displayed)),
        _PlaceBar(
          orderState: orderState,
          cartState: cart,
          profileState: profileState,
          total: total,
          fieldsValid: _fieldsValid,
          submitLock: submitLock,
          onPlace: onPlace,
          onRetry: onRetry,
        ),
      ],
    );
  }

  bool get _fieldsValid => checkoutFieldsValid(
    phone: phone.text,
    addressLine: address.text,
    city: city.text,
    area: area.text,
  );

  Widget? _blockingFeedback(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (checkoutCartMergeFailed(cartState)) {
      return CatalogFeedback(
        title: l10n.cartMergeFailed,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<CartBloc>().add(const CartRetryRequested());
        },
      );
    }
    if (checkoutCartPersistBlocked(cartState)) {
      return CatalogFeedback(
        title: l10n.cartPersistFailed,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<CartBloc>().add(const CartRetryRequested());
        },
      );
    }
    if (cartState is CartLoadFailure) {
      return CatalogFeedback(
        title: l10n.cartLoadFailed,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<CartBloc>().add(const CartRetryRequested());
        },
      );
    }
    if (profileState is ProfileLoadFailure &&
        _savedProfile(profileState) == null) {
      return CatalogFeedback(
        title: l10n.profileLoadFailed,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<ProfileCubit>().load();
        },
      );
    }
    if (orderState is OrderCheckoutLoadFailure &&
        checkoutDisplayedTotal(orderState) == null) {
      return CatalogFeedback(
        title: l10n.checkoutTotalFailed,
        icon: Icons.error_outline,
        actionLabel: l10n.retry,
        onAction: () {
          context.read<OrderBloc>().add(const OrderTotalReloadRequested());
        },
      );
    }
    return null;
  }

  bool get _stillLoading {
    if (!checkoutCartSettled(cartState) && cartState is! CartLoadFailure) {
      return true;
    }
    if (profileState is ProfileInitial || profileState is ProfileLoading) {
      return true;
    }
    if (orderState is OrderInitial || orderState is OrderCheckoutLoading) {
      return true;
    }
    return checkoutDisplayedTotal(orderState) == null;
  }

  Widget _form(BuildContext context, CartTotal total, List<CartLine> lines) {
    final l10n = AppLocalizations.of(context);
    final saved = _savedProfile(profileState);
    final placing = orderState is OrderPlacing;
    final fieldsEnabled = !placing && profileState is! ProfileSaving;
    return Form(
      key: formKey,
      autovalidateMode: showFieldErrors
          ? AutovalidateMode.always
          : AutovalidateMode.disabled,
      child: ListView(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.md,
          BosonSpacing.pageMargin,
          BosonSpacing.lg,
        ),
        children: [
          ..._notices(context, lines),
          _DeliveryCard(
            saved: saved,
            phone: phone,
            address: address,
            city: city,
            area: area,
            enabled: fieldsEnabled,
          ),
          const SizedBox(height: BosonSpacing.lg),
          const _CashOnDeliveryCard(),
          const SizedBox(height: BosonSpacing.lg),
          _SummaryCard(lines: lines, total: total, l10n: l10n),
        ],
      ),
    );
  }

  List<Widget> _notices(BuildContext context, List<CartLine> lines) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final status = BosonStatusColors.of(context);
    final notices = <Widget>[];
    if (checkoutUncertain(orderState)) {
      notices.add(
        CheckoutBanner(
          title: l10n.orderUncertainTitle,
          body: l10n.orderUncertainBody,
          background: scheme.secondaryContainer,
          foreground: scheme.onSecondaryContainer,
        ),
      );
    } else if (priceChanged || _failureIs<PriceChangedFailure>(orderState)) {
      notices.add(
        CheckoutBanner(
          title: l10n.priceChangedTitle,
          body: l10n.priceChangedBody,
          background: status.warningContainer,
          foreground: status.onWarningContainer,
        ),
      );
    } else if (_lineUnavailable(lines)) {
      notices.add(
        CheckoutBanner(
          title: l10n.itemUnavailableTitle,
          body: l10n.itemUnavailableBody,
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
        ),
      );
    } else if (_lineShort(lines) || _failureIs<StockFailure>(orderState)) {
      notices.add(
        CheckoutBanner(
          title: l10n.insufficientStockTitle,
          body: l10n.insufficientStockBody(_shortStock(lines)),
          background: status.warningContainer,
          foreground: status.onWarningContainer,
        ),
      );
    } else if (orderState case final OrderPlaceFailure failure) {
      notices.add(
        CheckoutBanner(
          title: l10n.checkoutPlaceFailed,
          body: checkoutFailureText(l10n, failure.failure),
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
        ),
      );
    } else if (profileState case final ProfileSaveFailure saveFailure) {
      notices.add(
        CheckoutBanner(
          title: l10n.checkoutPlaceFailed,
          body: checkoutFailureText(l10n, saveFailure.failure),
          background: scheme.errorContainer,
          foreground: scheme.onErrorContainer,
        ),
      );
    }
    if (notices.isEmpty) {
      return const [];
    }
    return [
      for (final notice in notices) ...[
        notice,
        const SizedBox(height: BosonSpacing.md),
      ],
    ];
  }
}

bool _failureIs<T extends Failure>(OrderState state) {
  return state is OrderPlaceFailure && state.failure is T;
}

bool _lineUnavailable(List<CartLine> lines) {
  for (final line in lines) {
    if (!line.isAvailable) {
      return true;
    }
  }
  return false;
}

bool _lineShort(List<CartLine> lines) {
  for (final line in lines) {
    if (line.isShort) {
      return true;
    }
  }
  return false;
}

int _shortStock(List<CartLine> lines) {
  for (final line in lines) {
    if (line.isShort) {
      return line.stock;
    }
  }
  return 0;
}

class _CheckoutHeader extends StatelessWidget {
  const _CheckoutHeader({required this.canLeave, required this.onLeave});

  final bool canLeave;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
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
            tooltip: l10n.back,
            onPressed: canLeave ? onLeave : null,
            icon: const BackButtonIcon(),
          ),
          Expanded(
            child: Text(
              l10n.checkoutTitle,
              textAlign: TextAlign.center,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: scheme.surfaceContainer,
              borderRadius: const BorderRadius.all(Radius.circular(999)),
            ),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: BosonSpacing.sm,
                vertical: BosonSpacing.xs,
              ),
              child: Text(
                l10n.checkoutCodChip,
                style: type.labelSm.copyWith(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeliveryCard extends StatelessWidget {
  const _DeliveryCard({
    required this.saved,
    required this.phone,
    required this.address,
    required this.city,
    required this.area,
    required this.enabled,
  });

  final Profile? saved;
  final TextEditingController phone;
  final TextEditingController address;
  final TextEditingController city;
  final TextEditingController area;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final hasSaved =
        saved != null &&
        ((saved!.addressLine ?? '').isNotEmpty ||
            (saved!.city ?? '').isNotEmpty);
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
                  child: Text(
                    l10n.contactAndDelivery,
                    style: type.titleMd.copyWith(color: scheme.onSurface),
                  ),
                ),
                if (hasSaved)
                  Text(
                    l10n.savedAddress,
                    style: type.caption.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: BosonSpacing.md),
            _CheckoutField(
              controller: phone,
              label: l10n.phoneNumber,
              hint: l10n.phoneHint,
              enabled: enabled,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              style: type.monoMd,
              validator: (value) => _phoneError(l10n, value ?? ''),
            ),
            const SizedBox(height: BosonSpacing.md),
            _CheckoutField(
              controller: address,
              label: l10n.addressLine,
              enabled: enabled,
              textInputAction: TextInputAction.next,
              maxLines: 2,
              maxLength: UpdateProfile.addressLineMaxLength,
              validator: (value) => _requiredError(
                l10n,
                value ?? '',
                empty: l10n.addressLineRequired,
                maxLength: UpdateProfile.addressLineMaxLength,
              ),
            ),
            const SizedBox(height: BosonSpacing.md),
            _CheckoutField(
              controller: city,
              label: l10n.city,
              enabled: enabled,
              textInputAction: TextInputAction.next,
              maxLength: UpdateProfile.cityMaxLength,
              validator: (value) => _requiredError(
                l10n,
                value ?? '',
                empty: l10n.cityRequired,
                maxLength: UpdateProfile.cityMaxLength,
              ),
            ),
            const SizedBox(height: BosonSpacing.md),
            _CheckoutField(
              controller: area,
              label: l10n.areaOptional,
              hint: l10n.areaHint,
              enabled: enabled,
              textInputAction: TextInputAction.done,
              maxLength: UpdateProfile.areaMaxLength,
              validator: (value) {
                final text = (value ?? '').trim();
                if (text.length > UpdateProfile.areaMaxLength) {
                  return l10n.fieldTooLong;
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}

String? _phoneError(AppLocalizations l10n, String value) {
  if (normalizeEgyptianPhone(value) is CanonicalEgyptianPhone) {
    return null;
  }
  return l10n.invalidEgyptianPhone;
}

String? _requiredError(
  AppLocalizations l10n,
  String value, {
  required String empty,
  required int maxLength,
}) {
  final text = value.trim();
  if (text.isEmpty) {
    return empty;
  }
  if (text.length > maxLength) {
    return l10n.fieldTooLong;
  }
  return null;
}

class _CheckoutField extends StatelessWidget {
  const _CheckoutField({
    required this.controller,
    required this.label,
    required this.enabled,
    required this.validator,
    this.hint,
    this.keyboardType,
    this.textInputAction,
    this.style,
    this.maxLines = 1,
    this.maxLength,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final bool enabled;
  final FormFieldValidator<String> validator;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  final int maxLines;
  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: type.labelMd.copyWith(color: scheme.onSurface)),
        const SizedBox(height: BosonSpacing.xs),
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          style: style,
          maxLines: maxLines,
          maxLength: maxLength,
          validator: validator,
          decoration: InputDecoration(hintText: hint, counterText: ''),
        ),
      ],
    );
  }
}

class _CashOnDeliveryCard extends StatelessWidget {
  const _CashOnDeliveryCard();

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
              l10n.paymentMethod,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(
                  Radius.circular(BosonRadii.md),
                ),
                border: Border.all(color: scheme.primary, width: 2),
              ),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
                child: Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(BosonRadii.sm),
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: 40,
                        child: Icon(Icons.payments, color: scheme.onPrimary),
                      ),
                    ),
                    const SizedBox(width: BosonSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.cashOnDelivery,
                            style: type.titleSm.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                          Text(
                            l10n.payOnArrival,
                            style: type.bodySm.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.check_circle, color: scheme.primary),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.lines,
    required this.total,
    required this.l10n,
  });

  final List<CartLine> lines;
  final CartTotal total;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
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
              l10n.orderSummary,
              style: type.titleMd.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: BosonSpacing.md),
            if (lines.isEmpty)
              Text(
                l10n.checkoutCartEmpty,
                style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              for (final line in lines) ...[
                _SummaryLine(line: line),
                const SizedBox(height: BosonSpacing.md),
              ],
            const Divider(),
            const SizedBox(height: BosonSpacing.sm),
            _MoneyRow(label: l10n.subtotal, amount: total.subtotal),
            const SizedBox(height: BosonSpacing.sm),
            _MoneyRow(label: l10n.shippingFee, amount: total.shipping),
            const SizedBox(height: BosonSpacing.sm),
            _MoneyRow(
              label: l10n.finalPayableTotal,
              amount: total.total,
              emphasize: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryLine extends StatelessWidget {
  const _SummaryLine({required this.line});

  final CartLine line;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final type = BosonTypeScale.of(context);
    final l10n = AppLocalizations.of(context);
    final variant = cartVariantLabel(line);
    final meta = <String>[
      ?variant,
      l10n.lineQuantity(line.quantity),
    ].join(' · ');
    final urls = context.read<CatalogImageUrls>();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox.square(
          dimension: 56,
          child: CatalogImage(url: urls.urlFor(line.thumbnailPath)),
        ),
        const SizedBox(width: BosonSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: type.titleSm.copyWith(color: scheme.onSurface),
              ),
              Text(
                meta,
                style: type.bodySm.copyWith(color: scheme.onSurfaceVariant),
              ),
              if (!line.isAvailable) ...[
                const SizedBox(height: BosonSpacing.xs),
                _LineFlag(
                  label: l10n.unavailable,
                  background: scheme.errorContainer,
                  foreground: scheme.onErrorContainer,
                ),
              ] else if (line.isShort) ...[
                const SizedBox(height: BosonSpacing.xs),
                _LineFlag(
                  label: l10n.onlyLeft(line.stock),
                  background: BosonStatusColors.of(context).warningContainer,
                  foreground: BosonStatusColors.of(context).onWarningContainer,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: BosonSpacing.sm),
        Text(
          formatPiasters(line.unitPricePiasters * line.quantity),
          style: type.priceSm.copyWith(color: scheme.onSurface),
        ),
      ],
    );
  }
}

class _LineFlag extends StatelessWidget {
  const _LineFlag({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      widthFactor: 1,
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: const BorderRadius.all(
            Radius.circular(BosonRadii.full),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: BosonSpacing.sm,
            vertical: BosonSpacing.xs,
          ),
          child: Text(
            label,
            style: BosonTypeScale.of(context).labelSm
                .copyWith(color: foreground),
          ),
        ),
      ),
    );
  }
}

class _MoneyRow extends StatelessWidget {
  const _MoneyRow({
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
    final labelStyle = emphasize
        ? type.titleMd.copyWith(color: scheme.onSurface)
        : type.bodyMd.copyWith(color: scheme.onSurfaceVariant);
    final amountStyle = emphasize
        ? type.priceLg.copyWith(color: scheme.primary)
        : type.monoMd.copyWith(color: scheme.onSurface);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(child: Text(label, style: labelStyle)),
        const SizedBox(width: BosonSpacing.md),
        Text(formatPiasters(amount), style: amountStyle),
      ],
    );
  }
}

class _PlaceBar extends StatelessWidget {
  const _PlaceBar({
    required this.orderState,
    required this.cartState,
    required this.profileState,
    required this.total,
    required this.fieldsValid,
    required this.submitLock,
    required this.onPlace,
    required this.onRetry,
  });

  final OrderState orderState;
  final CartState cartState;
  final ProfileState profileState;
  final CartTotal total;
  final bool fieldsValid;
  final bool submitLock;
  final VoidCallback onPlace;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lines = (cartState as CartReady).displayed;
    final placing = orderState is OrderPlacing || submitLock;
    final saving = profileState is ProfileSaving;
    final canPlace = canPlaceNormalOrder(
      cartReady: cartState is CartReady,
      cartEmpty: lines.isEmpty,
      reconciling: checkoutCartReconciling(cartState),
      lineBlocked: _lineUnavailable(lines) || _lineShort(lines),
      totalPiasters: total.total,
      fieldsValid: fieldsValid,
      saving: saving,
      placing: placing,
    );
    final canRetry = canRetryUncertainPlace(
      uncertain: checkoutUncertain(orderState),
      placing: orderState is OrderPlacing,
    );
    return Material(
      color: scheme.surface,
      elevation: 0,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: scheme.outlineVariant)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            BosonSpacing.pageMargin,
            BosonSpacing.md,
            BosonSpacing.pageMargin,
            BosonSpacing.md,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                onPressed: canPlace ? onPlace : null,
                child: placing
                    ? _PlacingLabel(label: l10n.placingOrder)
                    : Text(
                        l10n.placeOrderWithTotal(formatPiasters(total.total)),
                      ),
              ),
              if (canRetry) ...[
                const SizedBox(height: BosonSpacing.sm),
                OutlinedButton(
                  onPressed: onRetry,
                  child: Text(l10n.retryPlaceOrder),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PlacingLabel extends StatelessWidget {
  const _PlacingLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: BosonSpacing.sm),
        Text(label),
      ],
    );
  }
}
