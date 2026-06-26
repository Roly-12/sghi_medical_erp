import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class ComptableJournalScreen extends StatefulWidget {
  const ComptableJournalScreen({super.key});

  @override
  State<ComptableJournalScreen> createState() => _ComptableJournalScreenState();
}

class _ComptableJournalScreenState extends State<ComptableJournalScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _items = await _api.getJournalComptable();
    } catch (_) {
      _items = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Journal comptable',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView.builder(
                itemCount: _items.isEmpty ? 1 : _items.length,
                itemBuilder: (_, i) {
                  if (_items.isEmpty) {
                    return const Padding(padding: EdgeInsets.all(48), child: Center(child: Text('Journal vide')));
                  }
                  final j = _items[i];
                  return ListTile(
                    title: Text(j['type_operation']?.toString() ?? 'Écriture'),
                    subtitle: Text('${j['montant'] ?? 0} FCFA — ${j['reference'] ?? ''}'),
                  );
                },
              ),
            ),
    );
  }
}
