import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class BiologisteValidationScreen extends StatefulWidget {
  const BiologisteValidationScreen({super.key});

  @override
  State<BiologisteValidationScreen> createState() => _BiologisteValidationScreenState();
}

class _BiologisteValidationScreenState extends State<BiologisteValidationScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _examens = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _examens = await _api.getExamensEnAttente();
    } catch (_) {
      _examens = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _valider(int id) async {
    try {
      await _api.validerExamenBiologiste(id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Examen validé')));
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Validation biologiste',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _examens.isEmpty
                  ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Aucun examen en attente'))])
                  : ListView.builder(
                      itemCount: _examens.length,
                      itemBuilder: (_, i) {
                        final e = _examens[i];
                        return ListTile(
                          title: Text('${e['type_examen']}'),
                          subtitle: Text('${e['patient']} — ${e['statut']}'),
                          trailing: FilledButton(
                            onPressed: () => _valider(e['id'] as int),
                            child: const Text('Valider'),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
