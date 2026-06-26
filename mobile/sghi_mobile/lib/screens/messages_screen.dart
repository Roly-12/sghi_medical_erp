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

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _conversations = await _api.getConversations();
      _doctors = await _api.getPublicDoctors();
    } catch (_) {}
    setState(() => _loading = false);
  }

  Future<void> _selectConv(Map<String, dynamic> c) async {
    _active = c;
    _messages = await _api.getMessages(c['id'] as int);
    setState(() {});
  }

  Future<void> _newConversation(int medecinId) async {
    final res = await _api.creerConversation(medecinId);
    await _load();
    if (res['id'] != null) {
      final conv = _conversations.firstWhere(
        (c) => c['id'] == res['id'],
        orElse: () => {'id': res['id'], 'sujet': 'Question médicale'},
      );
      await _selectConv(conv);
    }
  }

  Future<void> _send() async {
    if (_active == null || _draft.text.trim().isEmpty) return;
    await _api.envoyerMessage(_active!['id'] as int, _draft.text.trim());
    _draft.clear();
    _messages = await _api.getMessages(_active!['id'] as int);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Messagerie'), backgroundColor: Colors.indigo),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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
                                    value: m['id'] as int,
                                    child: Text('Dr ${m['nom']}', overflow: TextOverflow.ellipsis),
                                  ))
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
