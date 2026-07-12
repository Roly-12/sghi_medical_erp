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
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      _rappels = await _api.getMesRappelsMedicaments();
    } catch (_) {
      _error = 'Impossible de charger vos rappels. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _ajouter() async {
    final lib = _libelleCtrl.text.trim();
    if (lib.isEmpty) return;
    try {
      await _api.creerRappelMedicament(lib, _heureCtrl.text.trim());
      await _load();
      final last = _rappels.isNotEmpty ? _rappels.last : null;
      final notifId = (last?['id'] as num?)?.toInt() ?? _rappels.length;
      final parts = _heureCtrl.text.split(':');
      await MedicationReminderService.instance.scheduleDaily(
        id: notifId,
        title: 'Rappel médicament',
        body: lib,
        hour: int.tryParse(parts.first) ?? 8,
        minute: int.tryParse(parts.length > 1 ? parts[1] : '0') ?? 0,
      );
      _libelleCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rappel ajouté')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  Future<void> _supprimer(Map<String, dynamic> r) async {
    final id = (r['id'] as num?)?.toInt();
    if (id == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le rappel ?'),
        content: Text('${r['libelle']} à ${r['heure_rappel']}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.supprimerRappelMedicament(id);
      await MedicationReminderService.instance.cancel(id);
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rappel supprimé')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Suppression impossible')),
        );
      }
    }
  }

  @override
  void dispose() {
    _libelleCtrl.dispose();
    _heureCtrl.dispose();
    super.dispose();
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
                if (_error != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade200),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent),
                        const SizedBox(width: 8),
                        Expanded(child: Text(_error!)),
                        TextButton(onPressed: _load, child: const Text('Réessayer')),
                      ],
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: SghiTheme.cardDecorationFor(context),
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
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                          tooltip: 'Supprimer',
                          onPressed: () => _supprimer(r),
                        ),
                      ),
                    )),
                const SiteFooter(),
              ],
            ),
    );
  }
}
