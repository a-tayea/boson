import 'dart:async';

import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Session restore. The native splash is the Android launch background.
///
/// The timer is cancelled in [dispose], including when a session arrives
/// first and the router leaves this page.
class SplashPage extends StatefulWidget {
  /// Creates the splash. [timeout] is 3 seconds in the app.
  const SplashPage({this.timeout = const Duration(seconds: 3), super.key});

  /// How long to wait for the startup snapshot before asking the bloc.
  final Duration timeout;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.timeout, () {
      if (!mounted) {
        return;
      }
      context.read<AuthBloc>().add(const BootstrapTimedOut());
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final wordmark = BosonTypeScale.of(context).displayLgMobile;
    // Design tracking is +0.06em on the display wordmark.
    final tracked = wordmark.copyWith(
      letterSpacing: (wordmark.fontSize ?? 0) * 0.06,
      color: Theme.of(context).colorScheme.primary,
    );
    return Scaffold(
      body: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(
          BosonSpacing.pageMargin,
          BosonSpacing.section,
          BosonSpacing.pageMargin,
          BosonSpacing.xl,
        ),
        child: Column(
          children: [
            const Spacer(),
            Text(l10n.appTitle, style: tracked),
            const Spacer(),
            const CircularProgressIndicator(),
            const SizedBox(height: BosonSpacing.md),
            Text(l10n.restoringSession),
          ],
        ),
      ),
    );
  }
}
