import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'config/app_routes.dart';
import 'database/sqflite_bootstrap.dart';
import 'navigation/app_router.dart';
import 'providers/patient_provider.dart';
import 'services/site_settings_service.dart';
import 'utils/app_auth.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initSqflitePlatform();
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
      listenable: SiteSettingsService.instance,
      builder: (context, _) {
        final primary = SiteSettingsService.instance.primaryColor;
        final siteName = SiteSettingsService.instance.nomSite;
        return MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => PatientProvider()),
          ],
          child: MaterialApp(
            title: siteName,
            theme: ThemeData(
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFFFAF8F4),
              colorScheme: ColorScheme.fromSeed(seedColor: primary, primary: primary),
              appBarTheme: AppBarTheme(
                backgroundColor: primary,
                foregroundColor: Colors.white,
              ),
            ),
            debugShowCheckedModeBanner: false,
            initialRoute: AppRoutes.accueil,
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
