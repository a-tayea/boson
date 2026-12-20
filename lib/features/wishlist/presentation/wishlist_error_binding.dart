import 'package:boson/features/wishlist/presentation/bloc/wishlist_bloc.dart';
import 'package:boson/features/wishlist/presentation/bloc/wishlist_state.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Shows one snackbar for a signed-in wishlist write or load-retry failure.
///
/// Hosted under [MaterialApp] so [ScaffoldMessenger] and localizations exist.
/// A listener on each heart would repeat the same error once per visible
/// button. The first id-load failure stays silent here; hearts remain
/// tappable and `/wishlist` owns that retry later.
class WishlistErrorBinding extends StatelessWidget {
  /// Creates a binding around [child].
  const WishlistErrorBinding({required this.child, super.key});

  /// The navigator below the binding.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return BlocListener<WishlistBloc, WishlistState>(
      listenWhen: _shouldShowError,
      listener: (context, state) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context).wishlistChangeNotSaved),
          ),
        );
      },
      child: child,
    );
  }
}

bool _shouldShowError(WishlistState previous, WishlistState current) {
  if (previous is WishlistReady && current is WishlistReady) {
    return current.mutationErrorId > previous.mutationErrorId;
  }
  if (previous is WishlistLoadFailure && current is WishlistLoadFailure) {
    return current.errorId > previous.errorId;
  }
  return false;
}
