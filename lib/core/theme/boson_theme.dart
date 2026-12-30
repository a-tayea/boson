import 'package:boson/core/widgets/boson_range_thumb.dart';
import 'package:flutter/material.dart';
import 'package:skeletonizer/skeletonizer.dart';

import 'boson_colors.dart';
import 'boson_spacing.dart';
import 'boson_status_colors.dart';
import 'boson_type_scale.dart';

/// Light Material 3 theme. Dark tokens stay unused.
final ThemeData bosonTheme = _buildBosonTheme();

final BosonTypeScale _type = BosonTypeScale.light();

ThemeData _buildBosonTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: _colorScheme,
    scaffoldBackgroundColor: BosonColors.surface,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [_statusColors, _type],
    textTheme: _textTheme(_type),
    dividerTheme: const DividerThemeData(
      color: BosonColors.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(style: _filledButton(_type)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: _outlinedButton(_type)),
    textButtonTheme: TextButtonThemeData(style: _textButton(_type)),
    iconButtonTheme: IconButtonThemeData(style: _iconButtonStyle),
    inputDecorationTheme: _inputDecoration(),
    cardTheme: const CardThemeData(
      color: BosonColors.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BosonRadii.stage)),
      ),
    ),
    badgeTheme: BadgeThemeData(
      backgroundColor: BosonColors.secondary,
      textColor: BosonColors.onSecondary,
      textStyle: _type.labelSm.copyWith(
        fontSize: 11,
        fontWeight: FontWeight.w600,
      ),
    ),
    chipTheme: _chipTheme(_type),
    searchBarTheme: _searchBarTheme(_type),
    navigationBarTheme: _navigationBarTheme(_type),
    snackBarTheme: _snackBarTheme(_type),
    popupMenuTheme: _popupMenuTheme(_type),
    sliderTheme: _sliderTheme(),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: BosonColors.secondary,
      refreshBackgroundColor: BosonColors.surface,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: BosonColors.secondary,
      selectionColor: BosonColors.secondary.withValues(alpha: 0.2),
      selectionHandleColor: BosonColors.secondary,
    ),
    // 0x75 is the 46% ink scrim.
    dialogTheme: DialogThemeData(
      backgroundColor: BosonColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      barrierColor: BosonColors.scrim.withAlpha(0x75),
      titleTextStyle: _type.headlineMd.copyWith(color: BosonColors.onSurface),
      contentTextStyle: _type.bodyMd.copyWith(
        color: BosonColors.onSurfaceVariant,
      ),
      insetPadding: const EdgeInsets.symmetric(
        horizontal: BosonSpacing.pageMargin,
        vertical: BosonSpacing.xl,
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BosonRadii.panel)),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: BosonColors.surface,
      modalBarrierColor: BosonColors.scrim.withAlpha(0x75),
      modalBackgroundColor: BosonColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: BosonColors.outline,
      dragHandleSize: const Size(36, BosonSpacing.xs),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(BosonRadii.sheet),
        ),
      ),
    ),
  );
}

/// Loading shapes in the stage color. The app puts this above its pages.
final bosonSkeleton = SkeletonizerConfigData(
  effectResolver: (_) => const ShimmerEffect(
    baseColor: BosonColors.surfaceContainer,
    highlightColor: BosonColors.surfaceContainerLow,
  ),
);

const _statusColors = BosonStatusColors(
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

/// [ColorScheme.light] is not used: its signature fills the deprecated
/// background roles. Tertiary is omitted because the design has no tertiary.
const ColorScheme _colorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: BosonColors.primary,
  onPrimary: BosonColors.onPrimary,
  primaryContainer: BosonColors.primaryContainer,
  onPrimaryContainer: BosonColors.onPrimaryContainer,
  secondary: BosonColors.secondary,
  onSecondary: BosonColors.onSecondary,
  secondaryContainer: BosonColors.secondaryContainer,
  onSecondaryContainer: BosonColors.onSecondaryContainer,
  error: BosonColors.error,
  onError: BosonColors.onError,
  errorContainer: BosonColors.errorContainer,
  onErrorContainer: BosonColors.onErrorContainer,
  surface: BosonColors.surface,
  onSurface: BosonColors.onSurface,
  surfaceDim: BosonColors.surfaceDim,
  surfaceContainerLowest: BosonColors.surfaceContainerLowest,
  surfaceContainerLow: BosonColors.surfaceContainerLow,
  surfaceContainer: BosonColors.surfaceContainer,
  surfaceContainerHigh: BosonColors.surfaceContainerHigh,
  onSurfaceVariant: BosonColors.onSurfaceVariant,
  outline: BosonColors.outline,
  outlineVariant: BosonColors.outlineVariant,
  inverseSurface: BosonColors.inverseSurface,
  onInverseSurface: BosonColors.onInverseSurface,
  scrim: BosonColors.scrim,
  shadow: BosonColors.onSurface,
  // No primary tint. Surfaces stay white or stage.
  surfaceTint: Colors.transparent,
);

TextTheme _textTheme(BosonTypeScale type) {
  return TextTheme(
    displayLarge: type.displayLg,
    displayMedium: type.displayLgMobile,
    // The design has no display-small size. Reuse headline-lg so this role
    // stays on the display family instead of the Material default face.
    displaySmall: type.headlineLg,
    headlineLarge: type.headlineLg,
    headlineMedium: type.headlineMd,
    headlineSmall: type.headlineSm,
    titleLarge: type.titleLg,
    titleMedium: type.titleMd,
    titleSmall: type.titleSm,
    bodyLarge: type.bodyLg,
    bodyMedium: type.bodyMd,
    bodySmall: type.bodySm,
    labelLarge: type.labelLg,
    labelMedium: type.labelMd,
    labelSmall: type.labelSm,
  );
}

const _buttonShape = WidgetStatePropertyAll<OutlinedBorder>(
  RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(BosonRadii.control)),
  ),
);

const _controlSize = WidgetStatePropertyAll<Size>(
  Size(BosonSpacing.touchTarget, BosonSpacing.control),
);

const _touchSize = WidgetStatePropertyAll<Size>(
  Size(BosonSpacing.touchTarget, BosonSpacing.touchTarget),
);

const _buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
  EdgeInsetsDirectional.symmetric(
    horizontal: BosonSpacing.pageMargin,
    vertical: BosonSpacing.sm,
  ),
);

ButtonStyle _filledButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _controlSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: _buttonPadding,
    shape: _buttonShape,
    elevation: const WidgetStatePropertyAll(0),
    animationDuration: const Duration(milliseconds: 100),
    backgroundColor: _whenDisabled(
      BosonColors.surfaceContainer,
      otherwise: BosonColors.primary,
    ),
    foregroundColor: _whenDisabled(
      BosonColors.disabled,
      otherwise: BosonColors.onPrimary,
    ),
    overlayColor: _pressedOverlay(BosonColors.onPrimary),
    textStyle: WidgetStatePropertyAll(type.labelLg),
  );
}

ButtonStyle _outlinedButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _controlSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: _buttonPadding,
    shape: _buttonShape,
    elevation: const WidgetStatePropertyAll(0),
    animationDuration: const Duration(milliseconds: 100),
    foregroundColor: _whenDisabled(
      BosonColors.disabled,
      otherwise: BosonColors.primary,
    ),
    side: const WidgetStatePropertyAll(
      BorderSide(color: BosonColors.outline, width: 1.5),
    ),
    overlayColor: _pressedOverlay(BosonColors.primary),
    textStyle: WidgetStatePropertyAll(type.labelLg),
  );
}

ButtonStyle _textButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _touchSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: const WidgetStatePropertyAll(
      EdgeInsetsDirectional.symmetric(horizontal: BosonSpacing.sm),
    ),
    shape: _buttonShape,
    animationDuration: const Duration(milliseconds: 100),
    foregroundColor: _whenDisabled(
      BosonColors.disabled,
      otherwise: BosonColors.secondary,
    ),
    overlayColor: _pressedOverlay(BosonColors.secondary),
    textStyle: WidgetStatePropertyAll(
      type.titleSm.copyWith(fontWeight: FontWeight.w600),
    ),
  );
}

WidgetStateProperty<Color?> _whenDisabled(
  Color disabled, {
  required Color otherwise,
}) {
  return WidgetStateProperty.resolveWith((states) {
    return states.contains(WidgetState.disabled) ? disabled : otherwise;
  });
}

WidgetStateProperty<Color?> _pressedOverlay(Color color) {
  return WidgetStateProperty.resolveWith((states) {
    if (states.contains(WidgetState.pressed)) {
      return color.withValues(alpha: 0.12);
    }
    if (states.contains(WidgetState.focused) ||
        states.contains(WidgetState.hovered)) {
      return color.withValues(alpha: 0.08);
    }
    return null;
  });
}

final _iconButtonStyle = ButtonStyle(
  fixedSize: _touchSize,
  minimumSize: _touchSize,
  tapTargetSize: MaterialTapTargetSize.padded,
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  shape: const WidgetStatePropertyAll(CircleBorder()),
  iconSize: const WidgetStatePropertyAll(24),
  foregroundColor: _whenDisabled(
    BosonColors.disabledIcon,
    otherwise: BosonColors.onSurface,
  ),
  overlayColor: _pressedOverlay(BosonColors.primary),
);

InputDecorationThemeData _inputDecoration() {
  const radius = BorderRadius.all(Radius.circular(BosonRadii.control));
  const enabled = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.outline),
  );
  const focused = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.primary, width: 1.5),
  );
  const error = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.error, width: 1.5),
  );
  const disabled = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.outlineVariant),
  );
  return InputDecorationThemeData(
    filled: true,
    fillColor: WidgetStateColor.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return BosonColors.surfaceContainer;
      }
      return states.contains(WidgetState.focused)
          ? BosonColors.surface
          : BosonColors.surfaceContainerLow;
    }),
    // 15 above and below a 24 dp line is the 54 dp control height.
    contentPadding: const EdgeInsetsDirectional.symmetric(
      horizontal: BosonSpacing.lg,
      vertical: 15,
    ),
    constraints: const BoxConstraints(minHeight: BosonSpacing.touchTarget),
    hintStyle: _type.bodyLg.copyWith(color: BosonColors.disabled),
    errorStyle: _type.caption.copyWith(color: BosonColors.error),
    errorMaxLines: 3,
    border: enabled,
    enabledBorder: enabled,
    focusedBorder: focused,
    errorBorder: error,
    focusedErrorBorder: error,
    disabledBorder: disabled,
  );
}

ChipThemeData _chipTheme(BosonTypeScale type) {
  return ChipThemeData(
    backgroundColor: BosonColors.surface,
    selectedColor: BosonColors.surface,
    disabledColor: BosonColors.surface,
    checkmarkColor: BosonColors.secondary,
    showCheckmark: false,
    side: const BorderSide(color: BosonColors.outline),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(BosonRadii.md)),
    ),
    padding: const EdgeInsetsDirectional.symmetric(
      horizontal: BosonSpacing.lg,
      vertical: 11,
    ),
    labelPadding: EdgeInsets.zero,
    labelStyle: type.bodySm.copyWith(color: BosonColors.onSurface),
    elevation: 0,
    pressElevation: 0,
    surfaceTintColor: Colors.transparent,
  );
}

SearchBarThemeData _searchBarTheme(BosonTypeScale type) {
  return SearchBarThemeData(
    backgroundColor: const WidgetStatePropertyAll(BosonColors.surfaceContainer),
    elevation: const WidgetStatePropertyAll(0),
    constraints: const BoxConstraints(minHeight: BosonSpacing.control),
    padding: const WidgetStatePropertyAll(
      EdgeInsetsDirectional.only(start: 18, end: BosonSpacing.xs),
    ),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BosonRadii.control)),
      ),
    ),
    textStyle: WidgetStatePropertyAll(
      type.bodyLg.copyWith(color: BosonColors.onSurface),
    ),
    hintStyle: WidgetStatePropertyAll(
      type.bodyMd.copyWith(color: BosonColors.onSurfaceVariant),
    ),
  );
}

NavigationBarThemeData _navigationBarTheme(BosonTypeScale type) {
  return NavigationBarThemeData(
    backgroundColor: BosonColors.surface,
    elevation: 0,
    height: 72,
    // The shell draws the particle on the top edge instead of an indicator.
    indicatorColor: Colors.transparent,
    overlayColor: _pressedOverlay(BosonColors.primary),
    surfaceTintColor: Colors.transparent,
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      final selected = states.contains(WidgetState.selected);
      return type.labelSm.copyWith(
        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? BosonColors.primary : BosonColors.onSurfaceVariant,
      );
    }),
    iconTheme: WidgetStateProperty.resolveWith((states) {
      final selected = states.contains(WidgetState.selected);
      return IconThemeData(
        size: 24,
        color: selected ? BosonColors.primary : BosonColors.onSurfaceVariant,
      );
    }),
  );
}

PopupMenuThemeData _popupMenuTheme(BosonTypeScale type) {
  return PopupMenuThemeData(
    color: BosonColors.surface,
    surfaceTintColor: Colors.transparent,
    shadowColor: BosonColors.scrim.withValues(alpha: 0.4),
    elevation: 12,
    menuPadding: const EdgeInsets.symmetric(vertical: BosonSpacing.sm),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(18)),
      side: BorderSide(color: BosonColors.outlineVariant),
    ),
    labelTextStyle: WidgetStatePropertyAll(
      type.bodyMd.copyWith(color: BosonColors.onSurface),
    ),
  );
}

SliderThemeData _sliderTheme() {
  return SliderThemeData(
    trackHeight: 2,
    activeTrackColor: BosonColors.primary,
    inactiveTrackColor: BosonColors.outline,
    disabledActiveTrackColor: BosonColors.outline,
    disabledInactiveTrackColor: BosonColors.outlineVariant,
    rangeThumbShape: const BosonRangeThumb(),
    thumbColor: BosonColors.secondary,
    overlayColor: BosonColors.secondary.withValues(alpha: 0.12),
    activeTickMarkColor: Colors.transparent,
    inactiveTickMarkColor: Colors.transparent,
    valueIndicatorColor: BosonColors.primary,
  );
}

SnackBarThemeData _snackBarTheme(BosonTypeScale type) {
  return SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    elevation: 0,
    insetPadding: const EdgeInsets.all(BosonSpacing.md),
    backgroundColor: BosonColors.inverseSurface,
    contentTextStyle: type.bodyMd.copyWith(color: BosonColors.onInverseSurface),
    actionTextColor: BosonColors.particleOnInk,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(BosonRadii.lg)),
    ),
  );
}
