import 'package:flutter/material.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import '../screens/login_screen.dart';

/// Garde d’accès — équivalent `router.beforeEach` (web).
class RouteGuard extends StatefulWidget {
  const RouteGuard({super.key, required this.route, required this.child});

  final String route;
  final Widget child;

  @override
  State<RouteGuard> createState() => _RouteGuardState();
}

class _RouteGuardState extends State<RouteGuard> {
  bool? _allowed;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    if (AppRoutes.isGuestPath(widget.route)) {
      setState(() => _allowed = true);
      return;
    }
    final auth = await AuthService.isAuthenticated();
    setState(() => _allowed = auth);
  }

  @override
  Widget build(BuildContext context) {
    if (_allowed == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_allowed!) {
      return LoginScreen(redirectRoute: widget.route);
    }
    return widget.child;
  }
}
