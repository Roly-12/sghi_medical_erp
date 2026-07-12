import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';

/// Messagerie médecin — thread + envoi (parité `MedecinMessagerie.vue` / conversations mobile).
class MedecinMessagerieScreen extends StatefulWidget {
  const MedecinMessagerieScreen({super.key});

  @override
  State<MedecinMessagerieScreen> createState() => _MedecinMessagerieScreenState();
}

class _MedecinMessagerieScreenState extends State<MedecinMessagerieScreen> {
  final _api = ApiService();
  final _draft = TextEditingController();

  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _messages = [];
  Map<String, dynamic>? _active;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _conversations = await _api.getConversations();
    } catch (_) {
      _error = 'Impossible de charger les conversations.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _selectConv(Map<String, dynamic> c) async {
    final id = parseId(c['id']);
    if (id == null) return;
    setState(() => _active = c);
    try {
      _messages = await _api.getMessages(id);
    } catch (_) {
      _messages = [];
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de charger les messages')),
        );
      }
    }
    if (mounted) setState(() {});
  }

  Future<void> _send() async {
    if (_active == null || _draft.text.trim().isEmpty) return;
    final id = parseId(_active!['id']);
    if (id == null) return;
    try {
      await _api.envoyerMessage(id, _draft.text.trim());
      _draft.clear();
      _messages = await _api.getMessages(id);
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message non envoyé')),
        );
      }
    }
    if (mounted) setState(() {});
  }

  int _unread(Map<String, dynamic> c) {
    final raw = c['unread_count'];
    if (raw is num) return raw.toInt();
    return int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Messagerie',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!),
                      TextButton(onPressed: _load, child: const Text('Réessayer')),
                    ],
                  ),
                )
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth > 600;
                    if (wide) return _wideLayout();
                    return _active == null ? _convList(full: true) : _threadView(showBack: true);
                  },
                ),
    );
  }

  Widget _wideLayout() {
    return Row(
      children: [
        SizedBox(width: 280, child: _convList(full: false)),
        const VerticalDivider(width: 1),
        Expanded(child: _active == null ? const Center(child: Text('Sélectionnez une conversation')) : _threadView(showBack: false)),
      ],
    );
  }

  Widget _convList({required bool full}) {
    if (_conversations.isEmpty) {
      return const Center(child: Text('Aucune conversation'));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        itemCount: _conversations.length,
        itemBuilder: (_, i) {
          final c = _conversations[i];
          final unread = _unread(c);
          return ListTile(
            selected: _active?['id'] == c['id'],
            leading: CircleAvatar(child: Text(_initial(c['patient']?.toString()))),
            title: Text(c['patient']?.toString() ?? 'Patient'),
            subtitle: Text(
              c['last_message']?.toString() ?? c['sujet']?.toString() ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: unread > 0
                ? CircleAvatar(radius: 12, backgroundColor: Colors.red, child: Text('$unread', style: const TextStyle(color: Colors.white, fontSize: 11)))
                : null,
            onTap: () => _selectConv(c),
          );
        },
      ),
    );
  }

  Widget _threadView({required bool showBack}) {
    return Column(
      children: [
        if (showBack)
          ListTile(
            leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => setState(() => _active = null)),
            title: Text(_active?['patient']?.toString() ?? 'Conversation'),
            subtitle: Text(_active?['sujet']?.toString() ?? ''),
          ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: _messages.length,
            itemBuilder: (_, i) {
              final m = _messages[i];
              final fromPatient = m['expediteur']?.toString() == 'patient';
              return Align(
                alignment: fromPatient ? Alignment.centerLeft : Alignment.centerRight,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  padding: const EdgeInsets.all(10),
                  constraints: const BoxConstraints(maxWidth: 320),
                  decoration: BoxDecoration(
                    color: fromPatient ? Colors.grey.shade200 : Colors.indigo.shade100,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(m['contenu']?.toString() ?? ''),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _draft,
                    decoration: const InputDecoration(
                      hintText: 'Répondre au patient…',
                      border: OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                IconButton(onPressed: _send, icon: const Icon(Icons.send, color: Colors.indigo)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String _initial(String? v) {
    final t = v?.trim() ?? '';
    return t.isEmpty ? 'P' : t.substring(0, 1).toUpperCase();
  }
}
