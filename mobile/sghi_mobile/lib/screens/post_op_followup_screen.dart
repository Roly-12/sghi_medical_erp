import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/site_footer.dart';

class PostOpFollowupScreen extends StatefulWidget {
  const PostOpFollowupScreen({super.key});

  @override
  State<PostOpFollowupScreen> createState() => _PostOpFollowupScreenState();
}

class _PostOpFollowupScreenState extends State<PostOpFollowupScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _historique = [];
  Map<String, dynamic>? _hosp;
  final _symptomesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  int _jour = 1;
  int _douleur = 0;
  double? _temp;
  bool _alerte = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final h = await _api.getHospitalisationRecentePostOp();
      _hosp = h['hospitalisation'] as Map<String, dynamic>?;
      _historique = await _api.getMesSuiviPostOp();
      if (_hosp == null && _historique.isEmpty) {
        _error = 'Espace réservé aux comptes patient avec hospitalisation récente.';
      }
    } catch (_) {
      _error = 'Impossible de charger votre historique de suivi. Réessayez plus tard.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _envoyer() async {
    try {
      await _api.creerSuiviPostOp({
        'jour_post_op': _jour,
        'douleur': _douleur,
        'temperature': _temp,
        'symptomes': _symptomesCtrl.text,
        'notes': _notesCtrl.text,
        'alerte_medecin': _alerte,
        'hospitalisation_id': _hosp?['id'],
      });
      _symptomesCtrl.clear();
      _notesCtrl.clear();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Suivi enregistré')));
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
      title: 'Suivi post-opératoire',
      variant: 'patient',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: SghiTheme.cardDecorationFor(context),
                    child: Column(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent),
                        const SizedBox(height: 8),
                        Text(_error!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
                        const SizedBox(height: 8),
                        TextButton(onPressed: _load, child: const Text('Réessayer')),
                      ],
                    ),
                  ),
                if (_hosp != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: SghiTheme.cardDecorationFor(context),
                    child: Text(
                      'Dernière sortie : ${_hosp!['motif']}\n'
                      'Entrée ${_hosp!['date_entree']}',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: SghiTheme.cardDecorationFor(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Jour post-op : $_jour', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Slider(
                        value: _jour.toDouble(),
                        min: 1,
                        max: 30,
                        divisions: 29,
                        label: '$_jour',
                        onChanged: (v) => setState(() => _jour = v.round()),
                      ),
                      Text('Douleur (0-10) : $_douleur'),
                      Slider(
                        value: _douleur.toDouble(),
                        min: 0,
                        max: 10,
                        divisions: 10,
                        onChanged: (v) => setState(() => _douleur = v.round()),
                      ),
                      TextField(
                        decoration: const InputDecoration(labelText: 'Température °C'),
                        keyboardType: TextInputType.number,
                        onChanged: (v) => _temp = double.tryParse(v),
                      ),
                      TextField(controller: _symptomesCtrl, decoration: const InputDecoration(labelText: 'Symptômes')),
                      TextField(controller: _notesCtrl, decoration: const InputDecoration(labelText: 'Notes')),
                      SwitchListTile(
                        title: const Text('Alerter le médecin'),
                        value: _alerte,
                        onChanged: (v) => setState(() => _alerte = v),
                      ),
                      FilledButton(onPressed: _envoyer, child: const Text('Enregistrer le suivi')),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Historique', style: TextStyle(fontWeight: FontWeight.bold)),
                ..._historique.map((s) => Card(
                      child: ListTile(
                        title: Text('J${s['jour_post_op']} — douleur ${s['douleur']}/10'),
                        subtitle: Text('${s['symptomes'] ?? ''}\n${s['date'] ?? ''}'),
                      ),
                    )),
                const SiteFooter(),
              ],
            ),
    );
  }
}
