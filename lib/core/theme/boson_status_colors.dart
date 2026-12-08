import 'package:flutter/material.dart';

import 'boson_colors.dart';

/// Success, warning, and info. Error stays on [ColorScheme].
final class BosonStatusColors extends ThemeExtension<BosonStatusColors> {
  const BosonStatusColors({
    required this.success,
    required this.onSuccess,
    required this.successContainer,
    required this.onSuccessContainer,
    required this.warning,
    required this.onWarning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.info,
    required this.onInfo,
    required this.infoContainer,
    required this.onInfoContainer,
  });

  factory BosonStatusColors.light() {
    return const BosonStatusColors(
      success: BosonColors.success,
      onSuccess: BosonColors.onSuccess,
      successContainer: BosonColors.successContainer,
      onSuccessContainer: BosonColors.onSuccessContainer,
      warning: BosonColors.warning,
      onWarning: BosonColors.onWarning,
      warningContainer: BosonColors.warningContainer,
      onWarningContainer: BosonColors.onWarningContainer,
      info: BosonColors.info,
      onInfo: BosonColors.onInfo,
      infoContainer: BosonColors.infoContainer,
      onInfoContainer: BosonColors.onInfoContainer,
    );
  }

  final Color success;
  final Color onSuccess;
  final Color successContainer;
  final Color onSuccessContainer;
  final Color warning;
  final Color onWarning;
  final Color warningContainer;
  final Color onWarningContainer;
  final Color info;
  final Color onInfo;
  final Color infoContainer;
  final Color onInfoContainer;

  static BosonStatusColors of(BuildContext context) {
    final colors = Theme.of(context).extension<BosonStatusColors>();
    if (colors == null) {
      throw StateError('BosonStatusColors is missing from ThemeData.');
    }
    return colors;
  }

  @override
  BosonStatusColors copyWith({
    Color? success,
    Color? onSuccess,
    Color? successContainer,
    Color? onSuccessContainer,
    Color? warning,
    Color? onWarning,
    Color? warningContainer,
    Color? onWarningContainer,
    Color? info,
    Color? onInfo,
    Color? infoContainer,
    Color? onInfoContainer,
  }) {
    return BosonStatusColors(
      success: success ?? this.success,
      onSuccess: onSuccess ?? this.onSuccess,
      successContainer: successContainer ?? this.successContainer,
      onSuccessContainer: onSuccessContainer ?? this.onSuccessContainer,
      warning: warning ?? this.warning,
      onWarning: onWarning ?? this.onWarning,
      warningContainer: warningContainer ?? this.warningContainer,
      onWarningContainer: onWarningContainer ?? this.onWarningContainer,
      info: info ?? this.info,
      onInfo: onInfo ?? this.onInfo,
      infoContainer: infoContainer ?? this.infoContainer,
      onInfoContainer: onInfoContainer ?? this.onInfoContainer,
    );
  }

  @override
  BosonStatusColors lerp(ThemeExtension<BosonStatusColors>? other, double t) {
    if (other is! BosonStatusColors) {
      return this;
    }
    return BosonStatusColors(
      success: Color.lerp(success, other.success, t) ?? success,
      onSuccess: Color.lerp(onSuccess, other.onSuccess, t) ?? onSuccess,
      successContainer:
          Color.lerp(successContainer, other.successContainer, t) ??
          successContainer,
      onSuccessContainer:
          Color.lerp(onSuccessContainer, other.onSuccessContainer, t) ??
          onSuccessContainer,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      onWarning: Color.lerp(onWarning, other.onWarning, t) ?? onWarning,
      warningContainer:
          Color.lerp(warningContainer, other.warningContainer, t) ??
          warningContainer,
      onWarningContainer:
          Color.lerp(onWarningContainer, other.onWarningContainer, t) ??
          onWarningContainer,
      info: Color.lerp(info, other.info, t) ?? info,
      onInfo: Color.lerp(onInfo, other.onInfo, t) ?? onInfo,
      infoContainer:
          Color.lerp(infoContainer, other.infoContainer, t) ?? infoContainer,
      onInfoContainer:
          Color.lerp(onInfoContainer, other.onInfoContainer, t) ??
          onInfoContainer,
    );
  }
}
