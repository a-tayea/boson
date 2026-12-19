import 'package:boson/features/orders/domain/entities/cart_total.dart';
import 'package:boson/features/orders/presentation/bloc/order_state.dart';
import 'package:boson/features/profile/domain/egyptian_phone.dart';
import 'package:boson/features/profile/domain/entities/profile.dart';
import 'package:boson/features/profile/domain/use_cases/profile_use_cases.dart';

/// Whether Checkout may leave while [state] is showing.
///
/// Placement keeps the page mounted so a later success can open
/// confirmation. Every other checkout state may pop.
bool checkoutLeaveAllowed(OrderState state) => state is! OrderPlacing;

/// Last server breakdown the page can show, if one has loaded.
CartTotal? checkoutDisplayedTotal(OrderState state) {
  return switch (state) {
    OrderCheckoutReady(:final total) => total,
    OrderCheckoutLoadFailure(:final total) => total,
    OrderPlacing(:final total) => total,
    OrderPlaceFailure(:final total) => total,
    _ => null,
  };
}

/// True after a lost place response, including while a retry is in flight.
bool checkoutUncertain(OrderState state) {
  return switch (state) {
    OrderCheckoutLoading(:final uncertain) => uncertain,
    OrderCheckoutReady(:final uncertain) => uncertain,
    OrderCheckoutLoadFailure(:final uncertain) => uncertain,
    OrderPlacing(:final uncertain) => uncertain,
    OrderPlaceFailure(:final uncertain) => uncertain,
    _ => false,
  };
}

/// Phone, address line, and city pass the checkout rules. Area may be blank.
bool checkoutFieldsValid({
  required String phone,
  required String addressLine,
  required String city,
  required String area,
}) {
  if (normalizeEgyptianPhone(phone) is! CanonicalEgyptianPhone) {
    return false;
  }
  final line = addressLine.trim();
  final cityText = city.trim();
  final areaText = area.trim();
  if (line.isEmpty || line.length > UpdateProfile.addressLineMaxLength) {
    return false;
  }
  if (cityText.isEmpty || cityText.length > UpdateProfile.cityMaxLength) {
    return false;
  }
  if (areaText.length > UpdateProfile.areaMaxLength) {
    return false;
  }
  return true;
}

/// True when the form already matches the stored delivery profile.
///
/// A match skips the profile write before a normal place.
bool deliveryMatchesSavedProfile({
  required Profile? profile,
  required String phone,
  required String addressLine,
  required String city,
  required String area,
}) {
  if (profile == null) {
    return false;
  }
  final normalized = normalizeEgyptianPhone(phone);
  if (normalized is! CanonicalEgyptianPhone) {
    return false;
  }
  return profile.phone == normalized.value &&
      profile.addressLine == addressLine.trim() &&
      profile.city == city.trim() &&
      (profile.area ?? '') == area.trim();
}

/// Normal Place order. The uncertain retry does not use this.
bool canPlaceNormalOrder({
  required bool cartReady,
  required bool cartEmpty,
  required bool reconciling,
  required bool lineBlocked,
  required int? totalPiasters,
  required bool fieldsValid,
  required bool saving,
  required bool placing,
}) {
  if (!cartReady || cartEmpty || reconciling || lineBlocked) {
    return false;
  }
  final total = totalPiasters;
  if (total == null || total == 0) {
    return false;
  }
  if (!fieldsValid || saving || placing) {
    return false;
  }
  return true;
}

/// The separate retry stays available after a lost response.
///
/// [placing] is the only extra block. An empty cart or a changed total
/// does not hide it.
bool canRetryUncertainPlace({required bool uncertain, required bool placing}) {
  return uncertain && !placing;
}
