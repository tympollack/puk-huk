import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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
        child: const PukHukApp(),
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

class PukHukApp extends ConsumerWidget {
  const PukHukApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
