import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

/// Profile stand-in. The only action is sign-out.
///
/// Home is opened while the session is still held, so the guard does not
/// send the signed-out user to the login wall.
class ProfilePlaceholderPage extends StatelessWidget {
  /// Creates the profile placeholder.
  const ProfilePlaceholderPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: OutlinedButton(
          onPressed: () {
            context.go('/');
            context.read<AuthBloc>().add(const SignOutRequested());
          },
          child: Text(l10n.signOut),
        ),
      ),
    );
  }
}
