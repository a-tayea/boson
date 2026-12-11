import 'dart:ui';

import 'package:boson/app.dart';
import 'package:boson/core/config/app_env.dart';
import 'package:boson/core/logging/app_logger.dart';
import 'package:boson/core/routing/app_router.dart';
import 'package:boson/core/routing/auth_router_refresh.dart';
import 'package:boson/core/supabase/supabase_health.dart';
import 'package:app_links/app_links.dart';
import 'package:boson/features/auth/data/auth_link_exchange.dart';
import 'package:boson/features/auth/data/datasources/supabase_auth_data_source.dart';
import 'package:boson/features/auth/data/recovery_attempt_store.dart';
import 'package:boson/features/auth/data/repositories/supabase_auth_repository.dart';
import 'package:boson/features/auth/domain/repositories/auth_repository.dart';
import 'package:boson/features/auth/domain/use_cases/auth_use_cases.dart';
import 'package:boson/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:boson/features/auth/presentation/bloc/auth_event.dart';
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
  final recoveryAttempts = RecoveryAttemptStore(
    SharedPreferencesGotrueAsyncStorage(),
  );
  await Supabase.initialize(
    url: env.supabaseUrl,
    publishableKey: env.supabasePublishableKey,
    debug: false,
    authOptions: FlutterAuthClientOptions(
      // This app exchanges each auth link once. The SDK listener would
      // exchange the same link again.
      detectSessionInUri: false,
      pkceAsyncStorage: recoveryAttempts,
    ),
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
    recoveryAttempts,
  );
  final authBloc = AuthBloc(
    signIn: SignIn(authRepository),
    signUp: SignUp(authRepository),
    signOut: SignOut(authRepository),
    captureSignOutFence: CaptureSignOutFence(authRepository),
    discardRecoveryAttempt: DiscardRecoveryAttempt(authRepository),
    signOutRecoveryIfCurrent: SignOutRecoveryIfCurrent(authRepository),
    updatePassword: UpdatePassword(authRepository),
    getCurrentUser: GetCurrentUser(authRepository),
    watchAuthChanges: WatchAuthChanges(authRepository),
  );
  // After the bloc listens. A cold-start link is delivered on this stream
  // once; a link opened while the app is running arrives on it later.
  AuthLinkExchange(
    links: AppLinks().uriLinkStream,
    exchangeUrl: client.auth.getSessionFromUrl,
    attempts: recoveryAttempts,
  ).start();
  final refresh = AuthRouterRefresh(authBloc.stream);
  final router = buildAppRouter(
    checkHealth: healthCheck.check,
    refreshListenable: refresh,
    readAuthState: () => authBloc.state,
    requestSignOut: () => authBloc.add(const SignOutRequested()),
  );
  runApp(
    RepositoryProvider<AuthRepository>.value(
      value: authRepository,
      child: BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: RepositoryProvider<SupabaseClient>.value(
          value: client,
          // No user-scoped blocs exist yet. Later milestones reset them here.
          child: BosonApp(router: router, onSignedOut: () {}),
        ),
      ),
    ),
  );
}
