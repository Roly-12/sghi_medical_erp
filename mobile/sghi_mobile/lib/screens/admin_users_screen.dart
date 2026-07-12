import 'package:flutter/material.dart';
import '../../services/api_service.dart';
import '../../utils/parse_id.dart';
import '../../widgets/app_scaffold.dart';
import '../../widgets/password_field.dart';

/// CRUD utilisateurs admin — aligné sur `AdminUsers.vue`.
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _users = [];
  List<Map<String, dynamic>> _passwordRequests = [];
  bool _loading = true;
  bool _saving = false;
  String? _error;

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _firstName = TextEditingController();
  final _lastName = TextEditingController();
  String _role = 'SECRETAIRE';
  bool _showPopup = true;

  static const _roles = [
    ('ADMIN', 'Administrateur'),
    ('SECRETAIRE', 'Secrétaire'),
    ('MEDECIN', 'Médecin'),
    ('INFIRMIER', 'Infirmier'),
    ('PHARMACIEN', 'Pharmacien'),
    ('LABORANTIN', 'Laborantin'),
    ('BIOLOGISTE', 'Biologiste'),
    ('COMPTABLE', 'Comptable'),
  ];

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
      final results = await Future.wait([
        _api.getAdminUsers(),
        _api.getPasswordRequests(),
      ]);
      _users = results[0];
      _passwordRequests = results[1];
    } catch (e) {
      _error = 'Impossible de charger les utilisateurs.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _createUser() async {
    setState(() => _saving = true);
    final res = await _api.createAdminUser({
      'email': _email.text.trim(),
      'password': _password.text,
      'role': _role,
      'first_name': _firstName.text.trim(),
      'last_name': _lastName.text.trim(),
      'show_popup_on_login': _showPopup,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (res['success'] == true) {
      _email.clear();
      _password.clear();
      _firstName.clear();
      _lastName.clear();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Utilisateur créé')));
      _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['error']?.toString() ?? 'Erreur création')),
      );
    }
  }

  Future<void> _editUser(Map<String, dynamic> u) async {
    final roleCtrl = ValueNotifier<String>(u['role']?.toString() ?? 'SECRETAIRE');
    final passCtrl = TextEditingController();
    final active = ValueNotifier<bool>(u['is_active'] != false);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Modifier ${u['username']}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder(
                valueListenable: roleCtrl,
                builder: (context, role, child) => DropdownButtonFormField<String>(
                  initialValue: role,
                  items: _roles.map((r) => DropdownMenuItem(value: r.$1, child: Text(r.$2))).toList(),
                  onChanged: (v) => roleCtrl.value = v ?? role,
                  decoration: const InputDecoration(labelText: 'Rôle'),
                ),
              ),
              const SizedBox(height: 8),
              PasswordField(controller: passCtrl, labelText: 'Nouveau mot de passe (optionnel)'),
              ValueListenableBuilder(
                valueListenable: active,
                builder: (context, on, child) => SwitchListTile(
                  title: const Text('Compte actif'),
                  value: on,
                  onChanged: (v) => active.value = v,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final data = <String, dynamic>{
                'role': roleCtrl.value,
                'is_active': active.value,
              };
              if (passCtrl.text.isNotEmpty) data['password'] = passCtrl.text;
              final res = await _api.updateAdminUser(parseIdOrThrow(u['id']), data);
              if (!ctx.mounted) return;
              Navigator.pop(ctx);
              if (res['success'] == true) {
                _load();
              } else {
                messenger.showSnackBar(
                  SnackBar(content: Text(res['error']?.toString() ?? 'Erreur')),
                );
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
  }

  Future<void> _deleteUser(Map<String, dynamic> u) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ?'),
        content: Text('Supprimer ${u['username']} ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    final res = await _api.deleteAdminUser(parseIdOrThrow(u['id']));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          res['success'] == true
              ? 'Supprimé'
              : (res['error']?.toString() ?? 'Action effectuée'),
        ),
      ),
    );
    _load();
  }

  Future<void> _resolveRequest(Map<String, dynamic> req, {required bool reject, String? password}) async {
    final res = await _api.resolvePasswordRequest(parseIdOrThrow(req['id']), {
      'reject': reject,
      if (!reject) 'new_password': password ?? '',
      'show_popup_on_login': true,
    });
    if (!mounted) return;
    if (res['success'] == true) {
      _load();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(res['error']?.toString() ?? 'Erreur')),
      );
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _firstName.dispose();
    _lastName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Utilisateurs',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
                  if (_passwordRequests.isNotEmpty) ...[
                    Text('Demandes mot de passe (${_passwordRequests.length})', style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    ..._passwordRequests.map((req) => _PasswordRequestCard(req: req, onResolve: _resolveRequest)),
                    const SizedBox(height: 20),
                  ],
                  Text('Nouvel utilisateur', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  PasswordField(controller: _password, labelText: 'Mot de passe'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _role,
                    items: _roles.map((r) => DropdownMenuItem(value: r.$1, child: Text(r.$2))).toList(),
                    onChanged: (v) => setState(() => _role = v ?? _role),
                    decoration: const InputDecoration(labelText: 'Rôle', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: _firstName, decoration: const InputDecoration(labelText: 'Prénom', border: OutlineInputBorder())),
                  const SizedBox(height: 8),
                  TextField(controller: _lastName, decoration: const InputDecoration(labelText: 'Nom', border: OutlineInputBorder())),
                  SwitchListTile(
                    title: const Text('Popup identifiants à la prochaine connexion'),
                    value: _showPopup,
                    onChanged: (v) => setState(() => _showPopup = v),
                  ),
                  FilledButton(
                    onPressed: _saving ? null : _createUser,
                    child: Text(_saving ? 'Création…' : 'Créer'),
                  ),
                  const SizedBox(height: 24),
                  Text('Comptes (${_users.length})', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  ..._users.map((u) {
                    final name = '${u['first_name'] ?? ''} ${u['last_name'] ?? ''}'.trim();
                    return Card(
                      child: ListTile(
                        title: Text(name.isNotEmpty ? name : u['username']?.toString() ?? ''),
                        subtitle: Text('${u['role']} — ${u['email'] ?? u['username']}'),
                        trailing: PopupMenuButton<String>(
                          onSelected: (a) {
                            if (a == 'edit') _editUser(u);
                            if (a == 'delete') _deleteUser(u);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(value: 'edit', child: Text('Modifier')),
                            const PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                          ],
                        ),
                        leading: Icon(
                          u['is_active'] == false ? Icons.block : Icons.check_circle,
                          color: u['is_active'] == false ? Colors.red : Colors.green,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
    );
  }
}

class _PasswordRequestCard extends StatefulWidget {
  const _PasswordRequestCard({required this.req, required this.onResolve});
  final Map<String, dynamic> req;
  final Future<void> Function(Map<String, dynamic> req, {required bool reject, String? password}) onResolve;

  @override
  State<_PasswordRequestCard> createState() => _PasswordRequestCardState();
}

class _PasswordRequestCardState extends State<_PasswordRequestCard> {
  final _pass = TextEditingController();

  @override
  void dispose() {
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.amber.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.req['username']?.toString() ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(widget.req['message']?.toString() ?? '', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            PasswordField(controller: _pass, labelText: 'Nouveau mot de passe'),
            Row(
              children: [
                FilledButton(
                  onPressed: () => widget.onResolve(widget.req, reject: false, password: _pass.text),
                  child: const Text('Valider'),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => widget.onResolve(widget.req, reject: true),
                  child: const Text('Refuser'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
