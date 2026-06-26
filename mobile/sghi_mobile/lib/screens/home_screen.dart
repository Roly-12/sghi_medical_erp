import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../config/app_routes.dart';
import '../services/auth_service.dart';
import 'dashboard_screen.dart';
import 'patient_home_screen.dart';

/// Point d'entrée après connexion — staff ou patient.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _loading = true;
  bool _isPatient = true;

  @override
  void initState() {
    super.initState();
    _resolveRole();
  }

  Future<void> _resolveRole() async {
    final auth = await const FlutterSecureStorage().read(key: 'isAuthenticated');
    if (auth != 'true') {
      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.login);
      }
      return;
    }
    final patient = await AuthService.isPatient();
    setState(() {
      _isPatient = patient;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return _isPatient ? const PatientHomeScreen() : const DashboardScreen();
  }
}
