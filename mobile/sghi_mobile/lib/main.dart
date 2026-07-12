import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/app_routes.dart';
import 'database/sqflite_bootstrap.dart';
import 'navigation/app_router.dart';
import 'providers/patient_provider.dart';
import 'services/site_settings_service.dart';
import 'services/theme_settings_service.dart';
import 'services/api_service.dart';
import 'theme/sghi_theme.dart';
import 'utils/app_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSqflitePlatform();
  await ApiService.purgeLegacyStoredApiUrl();
  try {
    await ThemeSettingsService.instance.load();
  } catch (e, st) {
    debugPrint('[SGHI] Thème non chargé (web/offline): $e\n$st');
  }
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    super.initState();
    SiteSettingsService.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        SiteSettingsService.instance,
        ThemeSettingsService.instance,
      ]),
      builder: (context, _) {
        final primary = SiteSettingsService.instance.primaryColor;
        final siteName = SiteSettingsService.instance.nomSite;
        return MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => PatientProvider()),
          ],
          child: MaterialApp(
            title: siteName,
            theme: SghiTheme.lightTheme(primary),
            darkTheme: SghiTheme.darkTheme(primary),
            themeMode: ThemeSettingsService.instance.themeMode,
            debugShowCheckedModeBanner: false,
            initialRoute: AppRoutes.bootstrap,
            routes: buildAppRoutes(),
            onUnknownRoute: (_) => MaterialPageRoute(builder: (_) => const HomeLandingRedirect()),
          ),
        );
      },
    );
  }
}

/// Redirige vers la route d’accueil selon le rôle (comme `/` sur le web).
class HomeLandingRedirect extends StatelessWidget {
  const HomeLandingRedirect({super.key});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String>(
      future: AppAuth.getHomeRoute(),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            Navigator.pushReplacementNamed(context, snap.data!);
          }
        });
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
