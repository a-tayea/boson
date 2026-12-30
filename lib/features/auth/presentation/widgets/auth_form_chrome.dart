import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_header.dart';
import 'package:boson/core/widgets/boson_notice.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Back control with a title next to it, or a centered lockup.
class AuthScreenHeader extends StatelessWidget {
  /// Creates a header. [middle] replaces [title] when the screen has a lockup.
  const AuthScreenHeader({
    required this.backLabel,
    required this.onBack,
    this.title,
    this.middle,
    super.key,
  });

  /// Semantic name of the back action.
  final String backLabel;

  /// Back action. Null disables the button. The screen decides where it goes.
  final VoidCallback? onBack;

  /// Short title. Ignored when [middle] is set.
  final String? title;

  /// Centered lockup. Used by the login screen.
  final Widget? middle;

  @override
  Widget build(BuildContext context) {
    final lockup = middle;
    if (lockup == null) {
      return BosonBackBar(tooltip: backLabel, onBack: onBack, title: title);
    }
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: BosonSpacing.sm,
        vertical: BosonSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: backLabel,
            onPressed: onBack,
            icon: const BackButtonIcon(),
          ),
          Expanded(child: Center(child: lockup)),
          const SizedBox(width: BosonSpacing.touchTarget),
        ],
      ),
    );
  }
}

/// Large light title with one quiet line under it.
class AuthHeading extends StatelessWidget {
  /// Creates the heading. [large] is the size used by the sign-in screen.
  const AuthHeading({
    required this.title,
    required this.subtitle,
    this.large = false,
    super.key,
  });

  /// What the screen is for.
  final String title;

  /// What happens next.
  final String subtitle;

  /// Uses the display size.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: (large ? type.displayLg : type.displayLgMobile).copyWith(
              color: scheme.onSurface,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          subtitle,
          style: type.bodyMd.copyWith(color: scheme.onSurfaceVariant),
        ),
        const SizedBox(height: BosonSpacing.xxl),
      ],
    );
  }
}

/// Column shell: pinned header, scrolling body, optional footer.
class AuthPageBody extends StatelessWidget {
  /// Creates the shell.
  const AuthPageBody({
    required this.header,
    required this.children,
    this.footer,
    super.key,
  });

  /// Pinned top row.
  final Widget header;

  /// Scrolling content below the header.
  final List<Widget> children;

  /// Pinned bottom content, such as the alternate-account link.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            header,
            Expanded(
              child: ListView(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  BosonSpacing.xl,
                  BosonSpacing.xl,
                  BosonSpacing.xl,
                  BosonSpacing.xl,
                ),
                children: children,
              ),
            ),
            if (footer != null)
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  BosonSpacing.xl,
                  BosonSpacing.xs,
                  BosonSpacing.xl,
                  BosonSpacing.md,
                ),
                child: footer,
              ),
          ],
        ),
      ),
    );
  }
}

/// Error container with an optional retry action.
class AuthErrorBanner extends StatelessWidget {
  /// Creates a banner. [onRetry] is omitted for an auth rejection.
  const AuthErrorBanner({required this.message, this.onRetry, super.key});

  /// What went wrong.
  final String message;

  /// Runs the last submission again.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return BosonNotice(
      kind: BosonNoticeKind.error,
      message: message,
      actionLabel: AppLocalizations.of(context).retry,
      onAction: onRetry,
      liveRegion: true,
    );
  }
}

/// Primary auth action. The label stays visible while [isLoading] is true.
class AuthSubmitButton extends StatelessWidget {
  /// Creates the button.
  const AuthSubmitButton({
    required this.label,
    required this.onPressed,
    this.loadingLabel,
    this.isLoading = false,
    super.key,
  });

  /// Resting label.
  final String label;

  /// Label shown with the spinner. Defaults to [label].
  final String? loadingLabel;

  /// Press handler. Ignored while [isLoading] so the press is not repeated.
  final VoidCallback onPressed;

  /// Whether the command is in flight.
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = isLoading ? (loadingLabel ?? label) : label;
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: isLoading ? _ignorePress : onPressed,
        child: isLoading
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: scheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: BosonSpacing.sm),
                  Text(shown),
                ],
              )
            : Text(shown),
      ),
    );
  }
}

void _ignorePress() {}
