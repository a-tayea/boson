import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/features/auth/presentation/bloc/auth_state.dart';
import 'package:boson/features/auth/presentation/widgets/auth_form_chrome.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Waiting state after signup when the host requires email confirmation.
///
/// There is no one-time code. The confirmation link is the same callback the
/// password reset uses, and the router leaves this screen when a session arrives.
class ConfirmEmailPage extends StatefulWidget {
  /// Creates the confirmation screen.
  const ConfirmEmailPage({super.key});

  @override
  State<ConfirmEmailPage> createState() => _ConfirmEmailPageState();
}

class _ConfirmEmailPageState extends State<ConfirmEmailPage> {
  var _leaving = false;
  var _openedLogin = false;

  /// Opens login only once this route is allowed to stay there.
  ///
  /// Pending confirmation sends every other known path back here, and a
  /// signed-out session is allowed to remain on this path. The button waits
  /// for [Unauthenticated], then moves.
  void _returnToSignIn() {
    if (_openedLogin) {
      return;
    }
    final state = context.read<AuthBloc>().state;
    if (state is Unauthenticated) {
      _openLogin();
      return;
    }
    setState(() => _leaving = true);
    context.read<AuthBloc>().add(const SignOutRequested());
  }

  void _openLogin() {
    if (_openedLogin || !mounted) {
      return;
    }
    _openedLogin = true;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    final scheme = Theme.of(context).colorScheme;

    return BlocListener<AuthBloc, AuthState>(
      listenWhen: (_, current) => _leaving && current is Unauthenticated,
      listener: (context, _) => _openLogin(),
      child: Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
              BosonSpacing.pageMargin,
              BosonSpacing.xl,
            ),
            child: Column(
              children: [
                const Spacer(),
                AuthFormCard(
                  child: Column(
                    children: [
                      ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: scheme.secondaryContainer,
                            shape: BoxShape.circle,
                          ),
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: Icon(
                              Icons.mark_email_unread_outlined,
                              size: 32,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: BosonSpacing.lg),
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.checkYourEmail,
                          textAlign: TextAlign.center,
                          style: type.headlineMd.copyWith(
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(height: BosonSpacing.sm),
                      Text(
                        l10n.confirmEmailBody,
                        textAlign: TextAlign.center,
                        style: type.bodyMd.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                AuthSubmitButton(
                  label: l10n.returnToSignIn,
                  isLoading: _leaving,
                  onPressed: _returnToSignIn,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
