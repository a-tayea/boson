import 'package:boson/features/cart/presentation/bloc/cart_bloc.dart';
import 'package:boson/features/cart/presentation/cart_display.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Cart-tab icon with the displayed quantity total.
///
/// The badge is omitted at zero, including before the first successful load
/// and on an empty cart.
class CartCountBadge extends StatelessWidget {
  /// Creates a badge over [icon].
  const CartCountBadge({required this.icon, super.key});

  /// The cart destination icon, selected or not.
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    final count = context.select<CartBloc, int>(
      (bloc) => displayedQuantityTotal(bloc.state),
    );
    if (count <= 0) {
      return icon;
    }
    return Semantics(
      container: true,
      label: AppLocalizations.of(context).cartBadgeLabel(count),
      child: ExcludeSemantics(
        child: Badge(label: Text('$count'), child: icon),
      ),
    );
  }
}
