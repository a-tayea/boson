import 'package:boson/features/catalog/presentation/bloc/product_list_bloc.dart';

/// Home and category list.
///
/// Search is a second subclass so the two screens do not share state.
/// The provider keys off this type. Home ignores sort changes. The behavior
/// lives on [ProductListBloc].
final class HomeProductListBloc extends ProductListBloc {
  /// Creates the process-lifetime list bloc. It does not load on its own.
  HomeProductListBloc({
    required super.getCategories,
    required super.getProducts,
  }) : super(locksHomeSort: true);
}
