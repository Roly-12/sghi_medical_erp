import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Fournisseurs — aligné sur `PharmacySuppliers.vue`.
class PharmacySuppliersScreen extends StatefulWidget {
  const PharmacySuppliersScreen({super.key});

  @override
  State<PharmacySuppliersScreen> createState() => _PharmacySuppliersScreenState();
}

class _PharmacySuppliersScreenState extends State<PharmacySuppliersScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  final _nom = TextEditingController();
  final _code = TextEditingController();
  final _contact = TextEditingController();
  final _tel = TextEditingController();
  final _email = TextEditingController();
  final _adresse = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nom.dispose();
    _code.dispose();
    _contact.dispose();
    _tel.dispose();
    _email.dispose();
    _adresse.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await _api.getPharmacySuppliers();
    } catch (_) {
      _items = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (_nom.text.trim().isEmpty || _code.text.trim().isEmpty) return;
    try {
      await _api.createPharmacySupplier({
        'nom': _nom.text.trim(),
        'code': _code.text.trim(),
        'contact_personne': _contact.text.trim(),
        'telephone': _tel.text.trim(),
        'email': _email.text.trim(),
        'adresse': _adresse.text.trim(),
      });
      _nom.clear();
      _code.clear();
      _contact.clear();
      _tel.clear();
      _email.clear();
      _adresse.clear();
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossible d\'ajouter')));
      }
    }
  }

  Future<void> _delete(int id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce fournisseur ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await _api.deletePharmacySupplier(id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Fournisseurs',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Text('Ajouter un fournisseur', style: TextStyle(fontWeight: FontWeight.bold)),
                          TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom')),
                          TextField(controller: _code, decoration: const InputDecoration(labelText: 'Code')),
                          TextField(controller: _contact, decoration: const InputDecoration(labelText: 'Contact')),
                          TextField(controller: _tel, decoration: const InputDecoration(labelText: 'Téléphone')),
                          TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
                          TextField(controller: _adresse, decoration: const InputDecoration(labelText: 'Adresse'), maxLines: 2),
                          const SizedBox(height: 8),
                          FilledButton(onPressed: _submit, child: const Text('Ajouter')),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('${_items.length} fournisseur(s)', style: TextStyle(color: Colors.grey.shade600)),
                  ..._items.map((f) => Card(
                        child: ListTile(
                          title: Text(f['nom']?.toString() ?? ''),
                          subtitle: Text('${f['telephone'] ?? ''} · ${f['email'] ?? ''}\n${f['adresse'] ?? ''}'),
                          isThreeLine: true,
                          trailing: IconButton(
                            icon: const Icon(Icons.delete, color: Colors.red),
                            onPressed: () => _delete(parseIdOrThrow(f['id'])),
                          ),
                        ),
                      )),
                ],
              ),
            ),
    );
  }
}
