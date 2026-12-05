import 'dart:async';

import 'package:boson/core/error/result.dart';
import 'package:boson/core/theme/boson_spacing.dart';
import 'package:boson/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// Renders the Auth health probe. It does not create a Supabase client.
class FoundationPage extends StatefulWidget {
  const FoundationPage({required this.checkHealth, super.key});

  final Future<Result<void>> Function() checkHealth;

  @override
  State<FoundationPage> createState() => _FoundationPageState();
}

class _FoundationPageState extends State<FoundationPage> {
  _FoundationView _view = const _FoundationLoading();

  /// A slower check must not overwrite the result of a later Retry.
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final generation = ++_generation;
    if (_view is! _FoundationLoading) {
      setState(() => _view = const _FoundationLoading());
    }
    final result = await widget.checkHealth();
    if (!mounted || generation != _generation) {
      return;
    }
    setState(() {
      _view = switch (result) {
        Ok() => const _FoundationReady(),
        Err() => const _FoundationFailed(),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      body: Padding(
        padding: const EdgeInsetsDirectional.all(BosonSpacing.pageMargin),
        child: Align(
          alignment: AlignmentDirectional.center,
          child: switch (_view) {
            _FoundationLoading() => Text(l10n.connectionLoading),
            _FoundationReady() => Text(l10n.appTitle),
            _FoundationFailed() => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.connectionFailure, textAlign: TextAlign.center),
                const SizedBox(height: BosonSpacing.md),
                FilledButton(onPressed: _load, child: Text(l10n.retry)),
              ],
            ),
          },
        ),
      ),
    );
  }
}

sealed class _FoundationView {
  const _FoundationView();
}

final class _FoundationLoading extends _FoundationView {
  const _FoundationLoading();
}

final class _FoundationReady extends _FoundationView {
  const _FoundationReady();
}

final class _FoundationFailed extends _FoundationView {
  const _FoundationFailed();
}
