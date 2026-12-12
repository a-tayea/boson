import 'package:boson/features/catalog/presentation/bloc/home_product_list_bloc.dart';
import 'package:boson/features/catalog/presentation/bloc/product_list_event.dart';
import 'package:boson/features/catalog/presentation/catalog_list_location.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Loads the shared list when the Home or category route changes.
///
/// The remembered value is only a list location. A product path does not
/// replace it, so Back from a product finds the same category and does not
/// dispatch. Give this widget a stable key so a rebuild cannot forget that
/// value.
final class CatalogListSync extends StatefulWidget {
  /// Creates a sync around [child].
  const CatalogListSync({required this.child, super.key});

  /// The shell. This widget does not build catalog UI.
  final Widget child;

  @override
  State<CatalogListSync> createState() => _CatalogListSyncState();
}

class _CatalogListSyncState extends State<CatalogListSync> {
  String? _listLocation;
  var _ticket = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = catalogListLocation(GoRouterState.of(context).uri.path);
    if (next == null || next == _listLocation) {
      return;
    }
    _listLocation = next;
    final ticket = ++_ticket;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || ticket != _ticket) {
        return;
      }
      context.read<HomeProductListBloc>().add(
        ProductListRequested(categorySlug: _slugOf(next)),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

String? _slugOf(String location) {
  if (location == '/') {
    return null;
  }
  return location.split('/').last;
}
