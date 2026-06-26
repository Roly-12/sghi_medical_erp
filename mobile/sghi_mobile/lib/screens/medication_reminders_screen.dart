import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/medication_reminder_service.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/site_footer.dart';

class MedicationRemindersScreen extends StatefulWidget {
  const MedicationRemindersScreen({super.key});

  @override
  State<MedicationRemindersScreen> createState() => _MedicationRemindersScreenState();
}

class _MedicationRemindersScreenState extends State<MedicationRemindersScreen> {
  final _api = ApiService();
  final _libelleCtrl = TextEditingController();
  final _heureCtrl = TextEditingController(text: '08:00');
  List<Map<String, dynamic>> _rappels = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      _rappels = await _api.getMesRappelsMedicaments();
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _ajouter() async {
    final lib = _libelleCtrl.text.trim();
    if (lib.isEmpty) return;
    try {
      await _api.creerRappelMedicament(lib, _heureCtrl.text.trim());
      final parts = _heureCtrl.text.split(':');
      await MedicationReminderService.instance.scheduleDaily(
        id: _rappels.length + 1,
        title: 'Rappel médicament',
        body: lib,
        hour: int.tryParse(parts.first) ?? 8,
        minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
      );
      _libelleCtrl.clear();
      await _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Rappels médicaments',
      variant: 'patient',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: SghiTheme.cardDecoration,
                  child: Column(
                    children: [
                      TextField(controller: _libelleCtrl, decoration: const InputDecoration(labelText: 'Médicament / soin')),
                      const SizedBox(height: 8),
                      TextField(controller: _heureCtrl, decoration: const InputDecoration(labelText: 'Heure (HH:MM)')),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _ajouter, child: const Text('Ajouter un rappel')),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                ..._rappels.map((r) => Card(
                      child: ListTile(
                        leading: const Icon(Icons.alarm, color: SghiTheme.teal),
                        title: Text(r['libelle']?.toString() ?? ''),
                        subtitle: Text('À ${r['heure_rappel']}'),
                      ),
                    )),
                const SiteFooter(),
              ],
            ),
    );
  }
}
