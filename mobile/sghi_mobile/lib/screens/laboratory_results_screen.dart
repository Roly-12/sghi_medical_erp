import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import 'pdf_viewer_screen.dart';

/// Résultats labo staff/biologiste — parité `LaboratoryResults.vue`.
class LaboratoryResultsScreen extends StatefulWidget {
  const LaboratoryResultsScreen({super.key});

  @override
  State<LaboratoryResultsScreen> createState() => _LaboratoryResultsScreenState();
}

class _LaboratoryResultsScreenState extends State<LaboratoryResultsScreen> {
  final _api = ApiService();

  List<Map<String, dynamic>> _examens = [];
  Map<String, dynamic>? _selected;
  Map<String, dynamic>? _resultat;
  bool _loading = true;
  bool _loadingResult = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final all = await _api.getExamens();
      _examens = all.where((e) {
        final s = e['statut']?.toString() ?? '';
        return s == 'VALIDE' || s == 'PUBLIE';
      }).toList();
    } catch (_) {
      _examens = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _select(Map<String, dynamic> e) async {
    setState(() {
      _selected = e;
      _resultat = null;
      _loadingResult = true;
    });
    try {
      _resultat = await _api.getResultatExamen(parseIdOrThrow(e['id']));
    } catch (_) {
      _resultat = null;
    }
    if (mounted) setState(() => _loadingResult = false);
  }

  void _openPdf(int id, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PdfViewerScreen(
          title: title,
          urlPath: _api.getExamenPdfPath(id),
        ),
      ),
    );
  }

  String _statutLabel(String? s) {
    switch (s) {
      case 'VALIDE':
        return 'Validé';
      case 'PUBLIE':
        return 'Publié';
      default:
        return s ?? '';
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Résultats d\'analyses',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: LayoutBuilder(
                builder: (context, c) {
                  final wide = c.maxWidth > 700;
                  if (wide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 300, child: _listPanel()),
                        const VerticalDivider(width: 1),
                        Expanded(child: _detailPanel()),
                      ],
                    );
                  }
                  if (_selected != null) {
                    return Column(
                      children: [
                        ListTile(
                          leading: IconButton(
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => setState(() {
                              _selected = null;
                              _resultat = null;
                            }),
                          ),
                          title: Text(_selected!['type_examen']?.toString() ?? 'Examen'),
                        ),
                        Expanded(child: _detailPanel()),
                      ],
                    );
                  }
                  return _listPanel();
                },
              ),
            ),
    );
  }

  Widget _listPanel() {
    if (_examens.isEmpty) {
      return ListView(
        children: const [
          SizedBox(height: 120),
          Center(child: Text('Aucun examen validé ou publié')),
        ],
      );
    }
    return ListView.builder(
      itemCount: _examens.length,
      itemBuilder: (_, i) {
        final e = _examens[i];
        final selected = _selected?['id'] == e['id'];
        return ListTile(
          selected: selected,
          title: Text(e['type_examen']?.toString() ?? 'Examen'),
          subtitle: Text('${e['patient'] ?? ''} · ${_statutLabel(e['statut']?.toString())}'),
          onTap: () => _select(e),
        );
      },
    );
  }

  Widget _detailPanel() {
    if (_selected == null) {
      return const Center(child: Text('Sélectionnez un examen'));
    }
    final e = _selected!;
    final id = parseIdOrThrow(e['id']);
    if (_loadingResult) {
      return const Center(child: CircularProgressIndicator());
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(e['type_examen']?.toString() ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        Text('Patient : ${e['patient'] ?? '—'}'),
        Text('Statut : ${_statutLabel(e['statut']?.toString())}'),
        const SizedBox(height: 16),
        if (_resultat != null) ...[
          const Text('Résultat', style: TextStyle(fontWeight: FontWeight.bold)),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 8, bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(_resultat!['resultat']?.toString() ?? ''),
          ),
          if ((_resultat!['commentaire']?.toString() ?? '').isNotEmpty) ...[
            const Text('Commentaire biologiste', style: TextStyle(fontWeight: FontWeight.bold)),
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 12),
              child: Text(_resultat!['commentaire'].toString()),
            ),
          ],
        ] else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Résultat non disponible pour cet examen'),
          ),
        FilledButton.icon(
          onPressed: () => _openPdf(id, e['type_examen']?.toString() ?? 'Examen'),
          icon: const Icon(Icons.picture_as_pdf),
          label: const Text('Télécharger PDF'),
        ),
      ],
    );
  }
}
