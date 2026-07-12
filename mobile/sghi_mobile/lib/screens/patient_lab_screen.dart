import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import 'pdf_viewer_screen.dart';

class PatientLabScreen extends StatefulWidget {
  const PatientLabScreen({super.key});

  @override
  State<PatientLabScreen> createState() => _PatientLabScreenState();
}

class _PatientLabScreenState extends State<PatientLabScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _examens = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _examens = await _api.getMesExamensLabo();
    } catch (_) {
      _error = 'Impossible de charger vos résultats. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mes résultats labo'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _error != null
                  ? ListView(
                      children: [
                        const SizedBox(height: 80),
                        Center(
                          child: Column(
                            children: [
                              const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                              const SizedBox(height: 12),
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 24),
                                child: Text(_error!, textAlign: TextAlign.center),
                              ),
                              const SizedBox(height: 12),
                              TextButton(onPressed: _load, child: const Text('Réessayer')),
                            ],
                          ),
                        ),
                      ],
                    )
                  : _examens.isEmpty
                  ? ListView(children: const [SizedBox(height: 80), Center(child: Text('Aucun résultat publié'))])
                  : ListView.builder(
                      itemCount: _examens.length,
                      itemBuilder: (context, i) {
                        final ex = _examens[i];
                        final id = parseIdOrThrow(ex['id']);
                        return Card(
                          margin: const EdgeInsets.all(12),
                          child: ExpansionTile(
                            leading: const Icon(Icons.science, color: Colors.indigo),
                            title: Text(ex['type_examen']?.toString() ?? 'Examen'),
                            subtitle: Text(ex['medecin']?.toString() ?? ''),
                            children: [
                              if ((ex['resultat']?.toString() ?? '').isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Text(ex['resultat'].toString()),
                                ),
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton.icon(
                                  icon: const Icon(Icons.picture_as_pdf),
                                  label: const Text('Compte-rendu PDF'),
                                  onPressed: () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => PdfViewerScreen(
                                        title: ex['type_examen']?.toString() ?? 'Résultat',
                                        urlPath: _api.getExamenPdfPath(id),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
