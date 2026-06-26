import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class MedecinMessagerieScreen extends StatefulWidget {
  const MedecinMessagerieScreen({super.key});

  @override
  State<MedecinMessagerieScreen> createState() =>
      _MedecinMessagerieScreenState();
}

class _MedecinMessagerieScreenState extends State<MedecinMessagerieScreen> {
  final _apiService = ApiService();

  List<dynamic> _conversations = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadConversations();
  }

  Future<void> _loadConversations() async {
    setState(() => _isLoading = true);
    try {
      final conversations = await _apiService.getConversations();
      setState(() {
        _conversations = conversations;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Messagerie',
      variant: 'staff',
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _conversations.isEmpty
          ? const Center(child: Text('Aucune conversation'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _conversations.length,
              itemBuilder: (context, index) {
                final conv = _conversations[index];
                return _conversationCard(conv);
              },
            ),
    );
  }

  Widget _conversationCard(dynamic conv) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      leading: CircleAvatar(
        child: Text(conv['patient']?.substring(0, 1) ?? 'P'),
      ),
      title: Text(conv['patient'] ?? 'Patient inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(conv['sujet'] ?? 'Nouvelle conversation'),
          const SizedBox(height: 4),
          Text(
            conv['last_message'] ?? 'Pas de message',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (conv['unread_count'] != null && conv['unread_count'] > 0)
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: Colors.red,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                conv['unread_count'].toString(),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
        ],
      ),
      onTap: () {
        // TODO: Navigate to conversation detail
      },
    ),
  );
}
