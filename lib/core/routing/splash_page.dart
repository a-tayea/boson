import 'dart:async';

import 'package:boson/core/theme/boson_colors.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/core/theme/boson_system_bars.dart';
import 'package:boson/core/theme/boson_type_scale.dart';
import 'package:boson/core/widgets/boson_orbit.dart';
import 'package:boson/core/widgets/boson_wordmark.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Session restore. The native splash is the Android launch background.
///
/// A particle circles the wordmark for as long as the page is up.
///
/// Both timers are cancelled in [dispose], including when a session arrives
/// first and the router leaves this page.
class SplashPage extends StatefulWidget {
  /// Creates the splash. [timeout] is 3 seconds in the app.
  const SplashPage({
    this.timeout = const Duration(seconds: 3),
    this.onSeen,
    super.key,
  });

  /// How long the splash stays up, even when the session is ready sooner.
  static const minimumTime = Duration(milliseconds: 1500);

  /// One turn of the particle around the wordmark.
  static const orbitPeriod = Duration(milliseconds: 2400);

  /// How long to wait for the startup snapshot before asking the bloc.
  final Duration timeout;

  /// Called once the page has been up for [minimumTime].
  final VoidCallback? onSeen;

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  Timer? _timer;
  Timer? _seenTimer;

  @override
  void initState() {
    super.initState();
    _seenTimer = Timer(SplashPage.minimumTime, () => widget.onSeen?.call());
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
    _seenTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final type = BosonTypeScale.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: bosonSystemBarsOnInk,
      child: Scaffold(
        backgroundColor: BosonColors.primary,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              const Center(
                child: BosonOrbit(
                  size: 264,
                  period: SplashPage.orbitPeriod,
                  angle: -42,
                  particleSize: 18,
                  ringColor: BosonColors.orbitOnInk,
                  particleColor: BosonColors.particleOnInk,
                  child: BosonWordmark(
                    fontSize: 32,
                    color: BosonColors.onPrimary,
                    particleColor: BosonColors.particleOnInk,
                    centered: true,
                  ),
                ),
              ),
              PositionedDirectional(
                start: BosonSpacing.pageMargin,
                end: BosonSpacing.pageMargin,
                bottom: 48,
                child: Text(
                  l10n.restoringSession,
                  textAlign: TextAlign.center,
                  style: type.bodySm.copyWith(color: BosonColors.onInkVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
