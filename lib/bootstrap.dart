import 'dart:ui';

import 'package:boson/app.dart';
import 'package:boson/core/config/app_env.dart';
import 'package:boson/core/logging/app_logger.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/supabase/supabase_health.dart';
import 'package:boson/features/auth/data/datasources/supabase_auth_data_source.dart';
import 'package:boson/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Builds the Supabase client, the auth repository, and starts the app.
///
/// Missing defines throw before initialization. That is a bad build, so it is
/// not turned into an ordinary failure. Supabase is initialized once, with
/// logging disabled.
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  final logger = AppLogger();
  FlutterError.onError = (details) {
    logger.logUnhandledFrameworkError(details.exception);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.logUnhandledPlatformError(error);
    return true;
  };

  final env = AppEnv.fromDefines();
  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    debug: false,
  );

  final healthCheck = SupabaseHealthCheck.dartIo(
    supabaseUrl: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    logger: logger,
  );
  final client = Supabase.instance.client;
  // Built after initialize so the in-memory session is already restored.
  final authRepository = SupabaseAuthRepository(
    SupabaseAuthDataSource(client.auth),
  );
  runApp(
    RepositoryProvider<AuthRepository>.value(
      value: authRepository,
      child: RepositoryProvider<SupabaseClient>.value(
        value: client,
        child: BosonApp(router: buildAppRouter(checkHealth: healthCheck.check)),
      ),
    ),
  );
}
