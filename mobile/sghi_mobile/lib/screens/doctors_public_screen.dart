import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../services/api_service.dart';
import '../config/app_routes.dart';
import '../widgets/app_scaffold.dart';
import '../theme/sghi_theme.dart';

/// Annuaire médecins — cartes alignées sur `DoctorsPublic.vue`.
class DoctorsPublicScreen extends StatefulWidget {
  const DoctorsPublicScreen({super.key});

  @override
  State<DoctorsPublicScreen> createState() => _DoctorsPublicScreenState();
}

class _DoctorsPublicScreenState extends State<DoctorsPublicScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _doctors = [];
  List<String> _specialites = [];
  bool _loading = true;
  String? _error;
  bool _apiOk = false;
  String _filter = '';
  String _search = '';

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
    _apiOk = await _api.checkHealth();
    try {
      _doctors = await _api.getDoctorsAnnuaire();
      final specs = <String>{};
      for (final m in _doctors) {
        final s = m['specialite']?.toString() ?? '';
        if (s.isNotEmpty) specs.add(s);
      }
      _specialites = specs.toList()..sort();
      if (_doctors.isEmpty && !_apiOk) {
        _error = 'Serveur injoignable.\n${ApiConfig.helpMessage}';
      } else if (_doctors.isEmpty) {
        _error = 'Aucun médecin en base.\nCréez-en un dans /manage/ (médecins).';
      }
    } catch (e) {
      _doctors = [];
      _error = e.toString().replaceFirst('Exception: ', '');
    }
    if (mounted) setState(() => _loading = false);
  }

  List<Map<String, dynamic>> get _filtered {
    var list = _doctors;
    if (_filter.isNotEmpty) {
      list = list.where((d) => d['specialite']?.toString() == _filter).toList();
    }
    final q = _search.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((d) {
        final text = '${d['nom']} ${d['prenom']} ${d['specialite']}'.toLowerCase();
        return text.contains(q);
      }).toList();
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return AppScaffold(
      title: 'Médecins',
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: _apiOk ? SghiTheme.tealSoft : Colors.orange.shade50,
            child: ListTile(
              dense: true,
              leading: Icon(
                _apiOk ? Icons.cloud_done : Icons.cloud_off,
                color: _apiOk ? SghiTheme.teal : Colors.orange.shade800,
                size: 20,
              ),
              title: Text(
                _apiOk ? 'API connectée' : 'API non joignable',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                _api.activeBaseUrl,
                style: const TextStyle(fontSize: 10, color: SghiTheme.inkMuted),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Rechercher par nom ou spécialité…',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          if (_specialites.isNotEmpty)
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                children: [
                  _chip('Tous', _filter.isEmpty, () => setState(() => _filter = '')),
                  ..._specialites.map((s) => _chip(s, _filter == s, () => setState(() => _filter = s))),
                ],
              ),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: filtered.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(24),
                            children: [
                              const SizedBox(height: 32),
                              Icon(Icons.medical_services_outlined, size: 48, color: SghiTheme.inkMuted),
                              const SizedBox(height: 16),
                              Text(_error ?? 'Aucun médecin trouvé', textAlign: TextAlign.center, style: const TextStyle(color: SghiTheme.inkMuted)),
                              const SizedBox(height: 16),
                              FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Réessayer')),
                            ],
                          )
                        : LayoutBuilder(
                            builder: (context, constraints) {
                              final cross = constraints.maxWidth >= 700 ? 2 : 1;
                              return GridView.builder(
                                padding: const EdgeInsets.all(12),
                                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: cross,
                                  crossAxisSpacing: 12,
                                  mainAxisSpacing: 12,
                                  mainAxisExtent: 220,
                                ),
                                itemCount: filtered.length,
                                itemBuilder: (_, i) => _DoctorCard(
                                  doctor: filtered[i],
                                  onBook: () => Navigator.pushNamed(context, AppRoutes.rendezVous),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label, style: const TextStyle(fontSize: 12)),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: SghiTheme.tealSoft,
        checkmarkColor: SghiTheme.teal,
      ),
    );
  }
}

class _DoctorCard extends StatelessWidget {
  const _DoctorCard({required this.doctor, required this.onBook});

  final Map<String, dynamic> doctor;
  final VoidCallback onBook;

  @override
  Widget build(BuildContext context) {
    final nom = doctor['nom']?.toString() ?? '';
    final prenom = doctor['prenom']?.toString() ?? '';
    final spec = doctor['specialite']?.toString() ?? '';
    final tel = doctor['telephone']?.toString() ?? '';
    final initials = '${prenom.isNotEmpty ? prenom[0] : ''}${nom.isNotEmpty ? nom[0] : ''}'.toUpperCase();

    return Container(
      decoration: SghiTheme.cardDecoration,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: 4, color: SghiTheme.teal),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          gradient: const LinearGradient(
                            colors: [SghiTheme.teal, Color(0xFF0A4A42)],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(initials, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(spec.toUpperCase(), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: SghiTheme.teal, letterSpacing: 0.5)),
                            Text('Dr $nom $prenom', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: SghiTheme.ink)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (tel.isNotEmpty)
                    Row(children: [
                      const Icon(Icons.call, size: 14, color: SghiTheme.inkMuted),
                      const SizedBox(width: 4),
                      Expanded(child: Text(tel, style: const TextStyle(fontSize: 12, color: SghiTheme.inkMuted))),
                    ]),
                  const Row(children: [
                    Icon(Icons.schedule, size: 14, color: SghiTheme.inkMuted),
                    SizedBox(width: 4),
                    Text('Sur rendez-vous', style: TextStyle(fontSize: 12, color: SghiTheme.inkMuted)),
                  ]),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: onBook,
                      icon: const Icon(Icons.calendar_month, size: 18),
                      label: const Text('Prendre RDV'),
                      style: FilledButton.styleFrom(backgroundColor: SghiTheme.teal),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
