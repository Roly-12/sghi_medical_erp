import 'package:flutter/material.dart';
import '../services/api_service.dart';

class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key});

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  final _api = ApiService();
  final _draft = TextEditingController();
  List<Map<String, dynamic>> _conversations = [];
  List<Map<String, dynamic>> _doctors = [];
  List<Map<String, dynamic>> _messages = [];
  Map<String, dynamic>? _active;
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
      _conversations = await _api.getConversations();
      _doctors = await _api.getPublicDoctors();
    } catch (_) {
      _error = 'Impossible de charger vos conversations. Vérifiez votre connexion et réessayez.';
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _selectConv(Map<String, dynamic> c) async {
    final id = _asInt(c['id']);
    if (id == null) return;
    _active = c;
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

  Future<void> _newConversation(int medecinId) async {
    try {
      final res = await _api.creerConversation(medecinId);
      await _load();
      if (res['id'] != null) {
        final conv = _conversations.firstWhere(
          (c) => c['id'] == res['id'],
          orElse: () => {'id': res['id'], 'sujet': 'Question médicale'},
        );
        await _selectConv(conv);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Impossible de créer la conversation')),
        );
      }
    }
  }

  Future<void> _send() async {
    if (_active == null || _draft.text.trim().isEmpty) return;
    final id = _asInt(_active!['id']);
    if (id == null) return;
    try {
      await _api.envoyerMessage(id, _draft.text.trim());
      _draft.clear();
      _messages = await _api.getMessages(id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Message non envoyé')),
        );
      }
    }
    if (mounted) setState(() {});
  }

  int? _asInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messagerie'), backgroundColor: Colors.indigo),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 32),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: const Text('Réessayer')),
                    ],
                  ),
                )
              : Row(
              children: [
                SizedBox(
                  width: 140,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: DropdownButton<int>(
                          isExpanded: true,
                          hint: const Text('Nouveau'),
                          items: _doctors
                              .map((m) => DropdownMenuItem(
                                    value: _asInt(m['id']),
                                    child: Text('Dr ${m['nom']}', overflow: TextOverflow.ellipsis),
                                  ))
                              .where((item) => item.value != null)
                              .toList(),
                          onChanged: (v) {
                            if (v != null) _newConversation(v);
                          },
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _conversations.length,
                          itemBuilder: (_, i) {
                            final c = _conversations[i];
                            return ListTile(
                              selected: _active?['id'] == c['id'],
                              title: Text(
                                c['medecin']?.toString() ?? c['sujet']?.toString() ?? '',
                                style: const TextStyle(fontSize: 12),
                              ),
                              onTap: () => _selectConv(c),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: _messages.length,
                          itemBuilder: (_, i) {
                            final m = _messages[i];
                            final isPatient = m['expediteur'] == 'patient';
                            return Align(
                              alignment: isPatient ? Alignment.centerRight : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: isPatient ? Colors.indigo.shade100 : Colors.grey.shade200,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(m['contenu']?.toString() ?? ''),
                              ),
                            );
                          },
                        ),
                      ),
                      if (_active != null)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _draft,
                                  decoration: const InputDecoration(
                                    hintText: 'Message...',
                                    border: OutlineInputBorder(),
                                  ),
                                ),
                              ),
                              IconButton(
                                onPressed: _send,
                                icon: const Icon(Icons.send, color: Colors.indigo),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
