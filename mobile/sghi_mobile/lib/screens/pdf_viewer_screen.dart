import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../services/api_service.dart';
import '../utils/open_pdf.dart';

/// Affiche un PDF authentifié (facture, labo). Sur le web : ouverture dans un nouvel onglet.
class PdfViewerScreen extends StatefulWidget {
  const PdfViewerScreen({super.key, required this.title, required this.urlPath});

  final String title;
  final String urlPath;

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  WebViewController? _controller;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final headers = await ApiService.authHeaders();
      final url = '${ApiService.baseUrl}${widget.urlPath}';

      if (kIsWeb) {
        final dio = Dio();
        final response = await dio.get<List<int>>(
          url,
          options: Options(
            responseType: ResponseType.bytes,
            headers: headers,
            connectTimeout: const Duration(seconds: 20),
            receiveTimeout: const Duration(seconds: 60),
          ),
        );
        final bytes = response.data;
        if (bytes == null || bytes.isEmpty) {
          throw Exception('Document vide');
        }
        openPdfInBrowser(Uint8List.fromList(bytes), widget.title);
        if (mounted) Navigator.pop(context);
        return;
      }

      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _loading = false);
            },
            onWebResourceError: (_) {
              if (mounted) {
                setState(() {
                  _loading = false;
                  _error = 'Impossible d\'afficher le document.';
                });
              }
            },
          ),
        )
        ..loadRequest(Uri.parse(url), headers: headers);

      if (mounted) {
        setState(() {
          _controller = controller;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible d\'ouvrir le PDF.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.picture_as_pdf, size: 48, color: Colors.grey),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 16),
                        FilledButton(onPressed: _init, child: const Text('Réessayer')),
                      ],
                    ),
                  ),
                )
              : _controller == null
                  ? const SizedBox.shrink()
                  : Stack(
                      children: [
                        WebViewWidget(controller: _controller!),
                      ],
                    ),
    );
  }
}
