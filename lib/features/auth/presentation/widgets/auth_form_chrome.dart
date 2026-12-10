import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Back control and an optional centered title for an auth screen.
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

  /// Centered title. Ignored when [middle] is set.
  final String? title;

  /// Centered lockup. Used by the login screen.
  final Widget? middle;

  @override
  Widget build(BuildContext context) {
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final lockup = middle;
    final label = title;
    return Row(
      children: [
        IconButton(
          tooltip: backLabel,
          onPressed: onBack,
          icon: const Icon(Icons.arrow_back),
        ),
        Expanded(
          child:
              lockup ??
              (label == null
                  ? const SizedBox.shrink()
                  : Text(
                      label,
                      textAlign: TextAlign.center,
                      style: type.titleMd.copyWith(color: scheme.onSurface),
                    )),
        ),
        const SizedBox(width: BosonSpacing.touchTarget),
      ],
    );
  }
}

/// White form card used by the auth screens.
class AuthFormCard extends StatelessWidget {
  /// Creates a card around [child].
  const AuthFormCard({required this.child, super.key});

  /// Form contents.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.lg),
        child: child,
      ),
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
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            BosonSpacing.pageMargin,
            0,
            BosonSpacing.pageMargin,
            BosonSpacing.xl,
          ),
          child: Column(
            children: [
              header,
              Expanded(child: ListView(children: children)),
              ?footer,
            ],
          ),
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
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;
    final retry = onRetry;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: const BorderRadius.all(Radius.circular(BosonRadii.md)),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.all(BosonSpacing.md),
          child: Row(
            children: [
              ExcludeSemantics(
                child: Icon(Icons.error_outline, color: scheme.error),
              ),
              const SizedBox(width: BosonSpacing.sm),
              Expanded(
                child: Text(
                  message,
                  style: type.bodySm.copyWith(color: scheme.onErrorContainer),
                ),
              ),
              if (retry != null)
                TextButton(onPressed: retry, child: Text(l10n.retry)),
            ],
          ),
        ),
      ),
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
