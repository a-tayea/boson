import 'package:flutter/material.dart';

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
    scaffoldBackgroundColor: BosonColors.surfaceDim,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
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
        borderRadius: BorderRadius.all(Radius.circular(BosonRadii.lg)),
        side: BorderSide(color: BosonColors.outlineVariant),
      ),
    ),
    chipTheme: _chipTheme(_type),
    searchBarTheme: _searchBarTheme(_type),
    navigationBarTheme: _navigationBarTheme(_type),
    snackBarTheme: _snackBarTheme(_type),
    // The dialog component is 24 dp. Cards stay at 16. 0x52 is the 32% scrim.
    dialogTheme: const DialogThemeData(
      backgroundColor: BosonColors.surface,
      barrierColor: Color(0x52000000),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(BosonRadii.xl)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: BosonColors.surface,
      modalBackgroundColor: BosonColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      showDragHandle: true,
      dragHandleColor: BosonColors.outline,
      dragHandleSize: Size(BosonSpacing.xxl, BosonSpacing.xs),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(BosonRadii.sheet),
        ),
      ),
    ),
  );
}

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
  // No primary tint. Surfaces stay white or canvas, with hairline borders.
  surfaceTint: Colors.transparent,
);

TextTheme _textTheme(BosonTypeScale type) {
  return TextTheme(
    displayLarge: type.displayLg,
    displayMedium: type.displayLgMobile,
    // The design has no display-small size. Reuse headline-lg so this role
    // stays on Red Hat Display instead of the Material default face.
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

const _buttonShape = WidgetStatePropertyAll<OutlinedBorder>(StadiumBorder());

const _buttonSize = WidgetStatePropertyAll<Size>(
  Size(BosonSpacing.touchTarget, BosonSpacing.touchTarget),
);

const _buttonPadding = WidgetStatePropertyAll<EdgeInsetsGeometry>(
  EdgeInsetsDirectional.symmetric(horizontal: BosonSpacing.xl),
);

ButtonStyle _filledButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _buttonSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: _buttonPadding,
    shape: _buttonShape,
    elevation: const WidgetStatePropertyAll(0),
    animationDuration: const Duration(milliseconds: 100),
    backgroundColor: const WidgetStatePropertyAll(BosonColors.primary),
    foregroundColor: const WidgetStatePropertyAll(BosonColors.onPrimary),
    overlayColor: _pressedOverlay,
    textStyle: WidgetStatePropertyAll(type.labelLg),
  );
}

ButtonStyle _outlinedButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _buttonSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: _buttonPadding,
    shape: _buttonShape,
    elevation: const WidgetStatePropertyAll(0),
    animationDuration: const Duration(milliseconds: 100),
    foregroundColor: const WidgetStatePropertyAll(BosonColors.primary),
    side: const WidgetStatePropertyAll(BorderSide(color: BosonColors.outline)),
    overlayColor: _pressedOverlay,
    textStyle: WidgetStatePropertyAll(type.labelLg),
  );
}

ButtonStyle _textButton(BosonTypeScale type) {
  return ButtonStyle(
    minimumSize: _buttonSize,
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: _buttonPadding,
    shape: _buttonShape,
    animationDuration: const Duration(milliseconds: 100),
    foregroundColor: const WidgetStatePropertyAll(BosonColors.primary),
    overlayColor: _pressedOverlay,
    textStyle: WidgetStatePropertyAll(type.labelLg),
  );
}

final _pressedOverlay = WidgetStateProperty.resolveWith<Color?>((states) {
  if (states.contains(WidgetState.pressed)) {
    return BosonColors.primary.withValues(alpha: 0.12);
  }
  return null;
});

final _iconButtonStyle = ButtonStyle(
  fixedSize: _buttonSize,
  minimumSize: _buttonSize,
  tapTargetSize: MaterialTapTargetSize.padded,
  padding: const WidgetStatePropertyAll(EdgeInsets.zero),
  shape: _buttonShape,
  iconSize: const WidgetStatePropertyAll(22),
  foregroundColor: const WidgetStatePropertyAll(BosonColors.onSurface),
  overlayColor: _pressedOverlay,
);

InputDecorationThemeData _inputDecoration() {
  const radius = BorderRadius.all(Radius.circular(BosonRadii.md));
  const enabled = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.outline),
  );
  const focused = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.primary),
  );
  const error = OutlineInputBorder(
    borderRadius: radius,
    borderSide: BorderSide(color: BosonColors.error, width: 2),
  );
  return const InputDecorationThemeData(
    filled: true,
    fillColor: BosonColors.surface,
    contentPadding: EdgeInsetsDirectional.symmetric(
      horizontal: BosonSpacing.md,
    ),
    constraints: BoxConstraints(minHeight: BosonSpacing.touchTarget),
    border: enabled,
    enabledBorder: enabled,
    focusedBorder: focused,
    errorBorder: error,
    focusedErrorBorder: error,
  );
}

ChipThemeData _chipTheme(BosonTypeScale type) {
  return ChipThemeData(
    backgroundColor: BosonColors.surfaceContainer,
    selectedColor: BosonColors.primaryContainer,
    disabledColor: BosonColors.surfaceContainerHigh,
    checkmarkColor: BosonColors.primary,
    side: const BorderSide(color: BosonColors.outlineVariant),
    shape: const StadiumBorder(),
    padding: const EdgeInsetsDirectional.symmetric(horizontal: 14, vertical: 6),
    labelStyle: type.labelSm,
    elevation: 0,
    pressElevation: 0,
    surfaceTintColor: Colors.transparent,
  );
}

SearchBarThemeData _searchBarTheme(BosonTypeScale type) {
  return SearchBarThemeData(
    backgroundColor: const WidgetStatePropertyAll(BosonColors.surfaceContainer),
    elevation: const WidgetStatePropertyAll(0),
    constraints: const BoxConstraints(minHeight: BosonSpacing.touchTarget),
    shape: const WidgetStatePropertyAll(
      StadiumBorder(side: BorderSide(color: BosonColors.outlineVariant)),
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
    indicatorColor: BosonColors.primaryContainer,
    indicatorShape: const StadiumBorder(),
    surfaceTintColor: Colors.transparent,
    labelTextStyle: WidgetStateProperty.resolveWith((states) {
      final selected = states.contains(WidgetState.selected);
      return type.labelSm.copyWith(
        color: selected ? BosonColors.primary : BosonColors.onSurfaceVariant,
      );
    }),
    iconTheme: WidgetStateProperty.resolveWith((states) {
      final selected = states.contains(WidgetState.selected);
      return IconThemeData(
        size: 22,
        color: selected
            ? BosonColors.onPrimaryContainer
            : BosonColors.onSurfaceVariant,
      );
    }),
  );
}

SnackBarThemeData _snackBarTheme(BosonTypeScale type) {
  return SnackBarThemeData(
    behavior: SnackBarBehavior.floating,
    backgroundColor: BosonColors.inverseSurface,
    contentTextStyle: type.bodyMd.copyWith(color: BosonColors.onInverseSurface),
    actionTextColor: BosonColors.snackbarAction,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(BosonRadii.md)),
    ),
  );
}
