import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../config/route_roles.dart';
import '../services/auth_service.dart';
import '../services/setup_gate_service.dart';
import '../utils/app_auth.dart';
import '../screens/login_screen.dart';

/// Garde d’accès — équivalent `router.beforeEach` (web Vue).
class RouteGuard extends StatefulWidget {
  const RouteGuard({super.key, required this.route, required this.child});

  final String route;
  final Widget child;

  @override
  State<RouteGuard> createState() => _RouteGuardState();
}

class _RouteGuardState extends State<RouteGuard> {
  bool? _allowed;
  String? _redirectRoute;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final route = widget.route;

    if (route != AppRoutes.installation && route != AppRoutes.bootstrap) {
      try {
        final needsSetup = await SetupGateService.fetchNeedsSetup();
        if (needsSetup) {
          setState(() {
            _allowed = false;
            _redirectRoute = AppRoutes.installation;
          });
          return;
        }
      } catch (_) {
        /* Laisse passer — bootstrap ou écran courant gère l'erreur réseau */
      }
    }

    if (AppRoutes.isGuestPath(route)) {
      final authedGuest = await AuthService.isAuthenticated();
      final tokenGuest = await AuthService.getAccessToken();
      if (authedGuest &&
          tokenGuest != null &&
          tokenGuest.isNotEmpty &&
          (route == AppRoutes.login ||
              route == AppRoutes.loginStaff ||
              route == AppRoutes.register)) {
        final home = await AppAuth.getHomeRoute();
        setState(() {
          _allowed = false;
          _redirectRoute = home;
        });
        return;
      }
      setState(() => _allowed = true);
      return;
    }

    final authed = await AuthService.isAuthenticated();
    if (!authed) {
      setState(() => _allowed = false);
      return;
    }

    final token = await AuthService.getAccessToken();
    if (token == null || token.isEmpty) {
      setState(() => _allowed = false);
      return;
    }

    final role = await AuthService.getRole();
    final isStaff = role != null && AuthService.staffRoles.contains(role);
    final isPatient = !isStaff;

    if (route == AppRoutes.dashboard && isPatient) {
      setState(() {
        _allowed = false;
        _redirectRoute = AppRoutes.monEspace;
      });
      return;
    }

    if (route == AppRoutes.messages && isStaff) {
      final target = role == 'MEDECIN'
          ? AppRoutes.medecinMessagerie
          : await AppAuth.getHomeRoute();
      setState(() {
        _allowed = false;
        _redirectRoute = target;
      });
      return;
    }

    if (isPatient) {
      final roles = RouteRoles.allowedRoles(route);
      if (roles != null && !roles.contains('PATIENT')) {
        setState(() {
          _allowed = false;
          _redirectRoute = AppRoutes.monEspace;
        });
        return;
      }
    }

    if (isStaff) {
      final roles = RouteRoles.allowedRoles(route);
      if (roles != null && !await AuthService.canAccessRoute(route)) {
        final home = await AppAuth.getHomeRoute();
        setState(() {
          _allowed = false;
          _redirectRoute = home;
        });
        return;
      }
    }

    setState(() => _allowed = true);
  }

  void _goRedirect() {
    if (_redirectRoute == null || !mounted) return;
    Navigator.pushReplacementNamed(context, _redirectRoute!);
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_allowed!) {
      if (_redirectRoute != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _goRedirect());
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      return LoginScreen(redirectRoute: widget.route);
    }
    return widget.child;
  }
}
