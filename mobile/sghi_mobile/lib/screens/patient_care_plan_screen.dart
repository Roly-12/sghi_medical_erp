import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/site_footer.dart';
import '../widgets/vitals_chart.dart';

class PatientCarePlanScreen extends StatefulWidget {
  const PatientCarePlanScreen({super.key});

  @override
  State<PatientCarePlanScreen> createState() => _PatientCarePlanScreenState();
}

class _PatientCarePlanScreenState extends State<PatientCarePlanScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic> _tendances = {};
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
      _plans = await _api.getMesPlansSoin();
      _tendances = await _api.getMesConstantesTendances();
    } catch (_) {
      _error = 'Impossible de charger votre plan de soins. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    final labels = (_tendances['labels'] as List?)?.map((e) => e.toString()).toList() ?? [];
    return AppScaffold(
      title: 'Mon plan de soins',
      variant: 'patient',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: SghiTheme.cardDecorationFor(context),
                      child: Column(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.redAccent, size: 28),
                          const SizedBox(height: 8),
                          Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: SghiTheme.inkMutedOf(context))),
                          const SizedBox(height: 8),
                          TextButton(onPressed: _load, child: const Text('Réessayer')),
                        ],
                      ),
                    )
                  else if (_plans.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: SghiTheme.cardDecorationFor(context),
                      child: Text('Aucun plan de soins actif.', style: TextStyle(color: SghiTheme.inkMutedOf(context))),
                    )
                  else
                    ..._plans.map((p) => Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: const Icon(Icons.healing, color: SghiTheme.teal),
                            title: Text(p['libelle']?.toString() ?? ''),
                            subtitle: Text(
                              'Toutes les ${p['frequence_heures'] ?? '?'} h'
                              '${p['prochaine_dose'] != null ? '\nProchaine : ${p['prochaine_dose']}' : ''}',
                            ),
                          ),
                        )),
                  if (labels.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    const Text('Évolution des constantes', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    VitalsChart(
                      title: 'Fréquence cardiaque',
                      labels: labels,
                      values: (_tendances['fc'] as List?)?.cast<num?>() ?? [],
                    ),
                    const SizedBox(height: 12),
                    VitalsChart(
                      title: 'Température °C',
                      labels: labels,
                      values: (_tendances['temp'] as List?)?.cast<num?>() ?? [],
                    ),
                  ],
                  const SiteFooter(),
                ],
              ),
            ),
    );
  }
}
