import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:url_launcher/url_launcher.dart';
import '../config/app_routes.dart';
import '../database/sqflite_bootstrap.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/storage_service.dart';

class ScanQRScreen extends StatefulWidget {
  const ScanQRScreen({super.key});

  @override
  State<ScanQRScreen> createState() => _ScanQRScreenState();
}

class _ScanQRScreenState extends State<ScanQRScreen> {
  final _apiService = ApiService();
  final _storageService = StorageService();
  MobileScannerController? _controller;
  final _manualController = TextEditingController();
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _controller = MobileScannerController();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _manualController.dispose();
    super.dispose();
  }

  Future<void> _onScanComplete(BarcodeCapture capture) async {
    final raw = capture.barcodes.first.rawValue;
    if (raw == null || raw.isEmpty) return;
    await _processRaw(raw);
  }

  Future<void> _processRaw(String raw) async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);

    try {
      if (raw.startsWith('http://') || raw.startsWith('https://')) {
        final uri = Uri.parse(raw);
        if (await canLaunchUrl(uri)) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Impossible d\'ouvrir le lien')),
          );
        }
        return;
      }

      final isStaff = await AuthService.isStaff();
      if (!isStaff) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Scan patient réservé au personnel')),
          );
        }
        return;
      }

      if (raw.contains('-')) {
        await _apiService.getPatientByUuid(raw);
      } else {
        await _apiService.getPatientById(raw);
      }

      if (mounted) {
        Navigator.pushReplacementNamed(context, AppRoutes.patientDetail, arguments: raw);
      }
    } catch (e) {
      if (isLocalDatabaseSupported) {
        try {
          final localPatient = await _storageService.getPatientById(raw);
          if (localPatient != null && mounted) {
            Navigator.pushReplacementNamed(context, AppRoutes.patientDetail, arguments: raw);
            return;
          }
        } catch (_) {}
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Patient non trouvé')),
        );
      }
    } finally {
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Scanner QR'),
          backgroundColor: Colors.indigo,
          foregroundColor: Colors.white,
        ),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.qr_code_scanner, size: 64, color: Colors.indigo),
              const SizedBox(height: 16),
              const Text(
                'Le scan caméra n\'est pas disponible sur le web. Saisissez l\'identifiant ou l\'UUID patient.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _manualController,
                decoration: const InputDecoration(
                  labelText: 'ID ou UUID patient',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _isProcessing
                    ? null
                    : () => _processRaw(_manualController.text.trim()),
                child: Text(_isProcessing ? 'Traitement…' : 'Ouvrir le dossier'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Scanner QR'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller?.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.switch_camera),
            onPressed: () => _controller?.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller!, onDetect: _onScanComplete),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: Colors.white),
                    SizedBox(height: 16),
                    Text('Traitement…', style: TextStyle(color: Colors.white)),
                  ],
                ),
              ),
            ),
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 2),
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
