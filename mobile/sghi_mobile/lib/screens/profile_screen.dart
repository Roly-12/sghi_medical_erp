import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/site_settings_service.dart';
import '../theme/sghi_theme.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/password_field.dart';

/// Équivalent `Profile.vue`.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService();
  final _nom = TextEditingController();
  final _prenom = TextEditingController();
  final _email = TextEditingController();
  final _telephone = TextEditingController();
  final _password = TextEditingController();
  final _mmNom = TextEditingController();
  final _mmNumero = TextEditingController();
  final _mmCode = TextEditingController();

  Map<String, dynamic> _user = {};
  Map<String, dynamic> _mmAccount = {};
  String? _photoUrl;
  bool _loading = true;
  bool _submitting = false;
  bool _submittingMm = false;
  bool _uploadingPhoto = false;
  bool _isPatient = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nom.dispose();
    _prenom.dispose();
    _email.dispose();
    _telephone.dispose();
    _password.dispose();
    _mmNom.dispose();
    _mmNumero.dispose();
    _mmCode.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _user = await _api.getMe();
      _isPatient = _user['role']?.toString() == 'PATIENT' || await AuthService.isPatient();
      _nom.text = _user['nom']?.toString() ?? '';
      _prenom.text = _user['prenom']?.toString() ?? '';
      _email.text = _user['email']?.toString() ?? '';
      _telephone.text = _user['telephone']?.toString() ?? '';
      final photo = SiteSettingsService.resolveLogoUrl(_user['photo']?.toString());
      _photoUrl = photo.isNotEmpty ? photo : null;
      if (_isPatient) {
        _mmAccount = await _api.getMobileMoneyAccount();
        _mmNom.text = _mmAccount['nom_du_compte']?.toString() ?? '';
        _mmNumero.text = _mmAccount['numero_paiement']?.toString() ?? '';
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveProfile() async {
    setState(() => _submitting = true);
    try {
      final data = {
        'nom': _nom.text.trim(),
        'prenom': _prenom.text.trim(),
        'email': _email.text.trim(),
        'telephone': _telephone.text.trim(),
      };
      if (_password.text.isNotEmpty) data['password'] = _password.text;
      await _api.updateProfile(data);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profil enregistré')));
        _password.clear();
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erreur lors de l\'enregistrement')),
        );
      }
    }
    if (mounted) setState(() => _submitting = false);
  }

  Future<void> _saveMobileMoney() async {
    setState(() => _submittingMm = true);
    try {
      await _api.saveMobileMoneyAccount({
        'nom_du_compte': _mmNom.text.trim(),
        'numero_paiement': _mmNumero.text.trim(),
        'code_confirmation': _mmCode.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Compte mobile money enregistré')));
        _mmCode.clear();
        await _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erreur lors de l\'enregistrement')),
        );
      }
    }
    if (mounted) setState(() => _submittingMm = false);
  }

  Future<void> _pickPhoto() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.image);
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    List<int>? bytes = file.bytes;
    if (bytes == null && file.path != null) {
      bytes = await XFile(file.path!).readAsBytes();
    }
    if (bytes == null) return;
    setState(() => _uploadingPhoto = true);
    try {
      await _api.uploadProfilePhoto(bytes, filename: file.name);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Photo mise à jour')));
        await _load();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de mettre à jour la photo')),
        );
      }
    }
    if (mounted) setState(() => _uploadingPhoto = false);
  }

  @override
  Widget build(BuildContext context) {
    final role = _user['role']?.toString() ?? '';
    return AppScaffold(
      title: 'Mon profil',
      variant: _isPatient ? 'patient' : 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 48,
                            backgroundColor: SghiTheme.tealSoft,
                            backgroundImage: _photoUrl != null ? NetworkImage(_photoUrl!) : null,
                            child: _photoUrl == null ? Icon(Icons.person, size: 48, color: SiteSettingsService.instance.primaryColor) : null,
                          ),
                          if (_uploadingPhoto)
                            Positioned.fill(
                              child: CircleAvatar(
                                radius: 48,
                                backgroundColor: Colors.black38,
                                child: const CircularProgressIndicator(color: Colors.white),
                              ),
                            ),
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Material(
                              color: SiteSettingsService.instance.primaryColor,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: _uploadingPhoto ? null : _pickPhoto,
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(Icons.camera_alt, color: Colors.white, size: 18),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_user['prenom'] ?? ''} ${_user['nom'] ?? _user['username'] ?? ''}'.trim(),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                            ),
                            if (_user['email'] != null) Text(_user['email'].toString(), style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                            if (role.isNotEmpty)
                              Text(role, style: TextStyle(color: SiteSettingsService.instance.primaryColor, fontSize: 12)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          TextField(controller: _nom, decoration: const InputDecoration(labelText: 'Nom')),
                          const SizedBox(height: 12),
                          TextField(controller: _prenom, decoration: const InputDecoration(labelText: 'Prénom')),
                          const SizedBox(height: 12),
                          TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email'), keyboardType: TextInputType.emailAddress),
                          const SizedBox(height: 12),
                          TextField(controller: _telephone, decoration: const InputDecoration(labelText: 'Téléphone'), keyboardType: TextInputType.phone),
                          const SizedBox(height: 12),
                          PasswordField(
                            controller: _password,
                            labelText: 'Mot de passe',
                            hintText: 'Laisser vide pour ne pas changer',
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: _submitting ? null : _saveProfile,
                              child: Text(_submitting ? 'Enregistrement…' : 'Enregistrer'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_isPatient) ...[
                    const SizedBox(height: 20),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Paiement mobile money', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('Compte utilisé pour vos paiements en ligne.', style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
                            const SizedBox(height: 16),
                            TextField(controller: _mmNom, decoration: const InputDecoration(labelText: 'Nom du titulaire')),
                            const SizedBox(height: 12),
                            TextField(controller: _mmNumero, decoration: const InputDecoration(labelText: 'Numéro mobile money'), keyboardType: TextInputType.phone),
                            const SizedBox(height: 12),
                            PasswordField(
                              controller: _mmCode,
                              labelText: 'Code confirmation (4 chiffres)',
                              maxLength: 4,
                              keyboardType: TextInputType.number,
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _submittingMm ? null : _saveMobileMoney,
                                child: Text(_submittingMm ? 'Enregistrement…' : (_mmAccount.isNotEmpty ? 'Mettre à jour' : 'Enregistrer le compte')),
                              ),
                            ),
                            if (_mmAccount.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Compte actuel : ${_mmAccount['nom_du_compte']} — ${_mmAccount['numero_paiement']}',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
