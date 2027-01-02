import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/auth/pukhuk_auth_handler.dart';
import 'core/router/app_router.dart';
import 'core/services/sso_auth_helper.dart';
import 'core/supabase_config.dart';
import 'core/theme/puk_huk_theme.dart';
import 'mock/mock_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to landscape — shuffleboard is a horizontal game
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: PukHukTheme.surface,
  ));

  try {
    await dotenv.load(fileName: '.env');
  } catch (e) {
    debugPrint('[Main] .env load skipped: $e');
  }

  final offlineMock = shouldBootInOfflineMockMode(
    isMockMode: SupabaseConfig.isMockMode,
    supabaseUrl: SupabaseConfig.url,
    supabaseAnonKey: SupabaseConfig.anonKey,
  );

  if (offlineMock) {
    debugPrint('[Main] Booting in offline sandbox mock mode (PUKHUK_MOCK_MODE=true).');
    runApp(
      ProviderScope(
        overrides: buildOfflineMockOverrides(),
        child: const PukHukApp(enableDeepLinks: false),
      ),
    );
    return;
  }

  final startupAuth = SsoAuthHelper.prepareStartupAuth();

  await Supabase.initialize(
    url: SupabaseConfig.url,
    anonKey: SupabaseConfig.anonKey,
    authOptions: FlutterAuthClientOptions(
      authFlowType: AuthFlowType.pkce,
      detectSessionInUri: startupAuth.allowDetectSessionInUri,
    ),
  );

  try {
    await SsoAuthHelper.hydrateOnStartup(
      client: Supabase.instance.client,
      supabaseUrl: SupabaseConfig.url,
      startupDecision: startupAuth,
    );
  } catch (e) {
    debugPrint('[Main] SSO startup hydration error: $e');
  }

  runApp(const ProviderScope(child: PukHukApp()));
}

class PukHukApp extends ConsumerStatefulWidget {
  final bool enableDeepLinks;

  const PukHukApp({super.key, this.enableDeepLinks = true});

  @override
  ConsumerState<PukHukApp> createState() => _PukHukAppState();
}

class _PukHukAppState extends ConsumerState<PukHukApp> {
  static const PukHukAuthHandler _authHandler = PukHukAuthHandler();
  StreamSubscription<Uri>? _deepLinkSub;

  @override
  void initState() {
    super.initState();
    if (widget.enableDeepLinks) {
      _initDeepLinks();
    }
  }

  void _initDeepLinks() {
    try {
      final appLinks = AppLinks();

      unawaited(
        appLinks.getInitialLink().then((uri) {
          if (uri != null && PukHukAuthHandler.extractPkceCode(uri) != null) {
            return _authHandler.handleDeepLink(uri);
          }
          return false;
        }).catchError((Object e) {
          debugPrint('[Main] Initial deep-link check skipped: $e');
          return false;
        }),
      );

      _deepLinkSub = appLinks.uriLinkStream.listen(
        (uri) {
          // Only handle custom-scheme pukhuk://auth?code=... callbacks here;
          // web https:// callbacks continue through SsoAuthHelper CSRF checks.
          if (PukHukAuthHandler.extractPkceCode(uri) != null) {
            unawaited(_authHandler.handleDeepLink(uri));
          }
        },
        onError: (Object e) {
          debugPrint('[Main] Deep-link stream error: $e');
        },
      );
    } catch (e) {
      debugPrint('[Main] Deep-link listener unavailable: $e');
    }
  }

  @override
  void dispose() {
    _deepLinkSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Puk Huk',
      theme: PukHukTheme.dark(),
      darkTheme: PukHukTheme.dark(),
      themeMode: ThemeMode.dark,
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
