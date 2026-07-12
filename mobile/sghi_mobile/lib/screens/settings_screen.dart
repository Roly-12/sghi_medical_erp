import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/site_settings_service.dart';
import '../widgets/app_scaffold.dart';

/// Paramètres établissement — aligné sur `Settings.vue`.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _api = ApiService();
  final _nom = TextEditingController();
  final _adresse = TextEditingController();
  final _telephone = TextEditingController();
  final _email = TextEditingController();
  final _footer = TextEditingController();
  final _couleurCtrl = TextEditingController();
  String? _logoUrl;
  bool _loading = true;
  bool _editing = false;
  bool _saving = false;
  bool _uploadingLogo = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nom.dispose();
    _adresse.dispose();
    _telephone.dispose();
    _email.dispose();
    _footer.dispose();
    _couleurCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await _api.getParametresSite();
      _nom.text = p['nom_site']?.toString() ?? '';
      _adresse.text = p['adresse_siege']?.toString() ?? '';
      _telephone.text = p['telephone_contact']?.toString() ?? '';
      _email.text = p['email_contact']?.toString() ?? '';
      _footer.text = p['footer_texte']?.toString() ?? '';
      _couleurCtrl.text = p['couleur_primaire']?.toString() ?? '#0d5c52';
      _logoUrl = SiteSettingsService.resolveLogoUrl(p['logo_url']?.toString());
      if (_logoUrl != null && _logoUrl!.isEmpty) _logoUrl = null;
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pickLogo() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    List<int>? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await XFile(file.path!).readAsBytes();
    }
    if (bytes == null) return;
    setState(() => _uploadingLogo = true);
    try {
      await _api.uploadSiteLogo(bytes, filename: file.name);
      await SiteSettingsService.instance.load(force: true);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Logo mis à jour')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de téléverser le logo')),
        );
      }
    }
    if (mounted) setState(() => _uploadingLogo = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await _api.updateParametresSite({
        'nom_site': _nom.text.trim(),
        'adresse_siege': _adresse.text.trim(),
        'telephone_contact': _telephone.text.trim(),
        'email_contact': _email.text.trim(),
        'footer_texte': _footer.text.trim(),
        'couleur_primaire': _couleurCtrl.text.trim(),
      });
      await SiteSettingsService.instance.load(force: true);
      if (mounted) {
        setState(() => _editing = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paramètres enregistrés')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible d\'enregistrer')),
        );
      }
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Paramètres',
      variant: 'staff',
      actions: [
        if (!_loading)
          TextButton(
            onPressed: _saving
                ? null
                : () {
                    if (_editing) {
                      _save();
                    } else {
                      setState(() => _editing = true);
                    }
                  },
            child: Text(
              _editing ? (_saving ? '…' : 'Enregistrer') : 'Modifier',
              style: const TextStyle(color: Colors.white),
            ),
          ),
      ],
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Logo de l\'établissement', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              if (_logoUrl != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(_logoUrl!, width: 72, height: 72, fit: BoxFit.contain),
                                )
                              else
                                Container(
                                  width: 72,
                                  height: 72,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: Colors.grey.shade300),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(Icons.image, color: Colors.grey),
                                ),
                              const SizedBox(width: 16),
                              FilledButton.icon(
                                onPressed: _uploadingLogo ? null : _pickLogo,
                                icon: _uploadingLogo
                                    ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                    : const Icon(Icons.upload),
                                label: const Text('Téléverser'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Text('Informations', style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          _field('Nom du site', _nom, editing: _editing),
                          _field('Adresse', _adresse, editing: _editing),
                          _field('Téléphone', _telephone, editing: _editing, keyboard: TextInputType.phone),
                          _field('Email contact', _email, editing: _editing, keyboard: TextInputType.emailAddress),
                          _field('Pied de page', _footer, editing: _editing),
                          if (_editing) ...[
                            const SizedBox(height: 8),
                            TextField(
                              controller: _couleurCtrl,
                              decoration: const InputDecoration(labelText: 'Couleur primaire (#hex)'),
                            ),
                          ] else
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Couleur primaire'),
                              trailing: Container(
                                width: 24,
                                height: 24,
                                decoration: BoxDecoration(
                                  color: SiteSettingsService.instance.primaryColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _field(String label, TextEditingController c, {required bool editing, TextInputType? keyboard}) {
    if (!editing) {
      return ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        subtitle: Text(c.text.isEmpty ? '—' : c.text),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        controller: c,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}
