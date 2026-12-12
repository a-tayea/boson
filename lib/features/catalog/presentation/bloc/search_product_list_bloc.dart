import 'package:boson/features/catalog/presentation/bloc/product_list_bloc.dart';

/// Search list.
///
/// A separate type so its query and filters cannot leak onto Home. The
/// provider keys off this type. Nothing loads until a screen sends an event.
final class SearchProductListBloc extends ProductListBloc {
  /// Creates the process-lifetime search bloc.
  SearchProductListBloc({
    required super.getCategories,
    required super.getProducts,
  });
}
