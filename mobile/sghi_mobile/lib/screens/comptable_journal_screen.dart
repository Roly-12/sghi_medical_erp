import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

/// Journal comptable — parité `ComptableJournal.vue`.
class ComptableJournalScreen extends StatefulWidget {
  const ComptableJournalScreen({super.key});

  @override
  State<ComptableJournalScreen> createState() => _ComptableJournalScreenState();
}

class _ComptableJournalScreenState extends State<ComptableJournalScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _typeFilter = 'Tous';
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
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

  double get _totalEntrees => _items
      .where((j) => j['type_ecriture']?.toString() == 'CREDIT')
      .fold(0.0, (s, j) => s + ((j['montant'] as num?)?.toDouble() ?? 0));

  double get _totalSorties => _items
      .where((j) => j['type_ecriture']?.toString() == 'DEBIT')
      .fold(0.0, (s, j) => s + ((j['montant'] as num?)?.toDouble() ?? 0));

  List<Map<String, dynamic>> get _filtered {
    var list = _items;
    if (_typeFilter != 'Tous') {
      list = list.where((j) => (j['type_operation'] ?? j['type_ecriture'])?.toString() == _typeFilter).toList();
    }
    final q = _search.text.trim().toLowerCase();
    if (q.isNotEmpty) {
      list = list.where((j) {
        final ref = j['reference']?.toString().toLowerCase() ?? '';
        final lib = j['libelle']?.toString().toLowerCase() ?? '';
        final type = j['type_operation']?.toString().toLowerCase() ?? '';
        return ref.contains(q) || lib.contains(q) || type.contains(q);
      }).toList();
    }
    return list;
  }

  Set<String> get _types {
    return _items
        .map((j) => (j['type_operation'] ?? j['type_ecriture'])?.toString())
        .whereType<String>()
        .toSet();
  }

  String _fcfa(dynamic v) {
    if (v is num) return '${v.toStringAsFixed(0)} FCFA';
    return '${v ?? 0} FCFA';
  }

  Future<void> _exportCsv() async {
    final rows = <String>[
      'date;type;libelle;montant;reference;hash',
      ..._filtered.map((j) {
        final date = j['date_operation'] ?? j['date_ecriture'] ?? '';
        final type = j['type_operation'] ?? j['type_ecriture'] ?? '';
        final lib = (j['libelle'] ?? j['type_operation'] ?? '').toString().replaceAll(';', ',');
        final montant = j['montant'] ?? 0;
        final ref = j['reference'] ?? '';
        final hash = j['hash_integrite'] ?? '';
        return '$date;$type;$lib;$montant;$ref;$hash';
      }),
    ];
    await SharePlus.instance.share(
      ShareParams(text: rows.join('\n'), subject: 'journal_comptable_sghi.csv'),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Export CSV partagé')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return AppScaffold(
      title: 'Journal comptable',
      variant: 'staff',
      actions: [
        IconButton(icon: const Icon(Icons.download), tooltip: 'Exporter CSV', onPressed: _exportCsv),
      ],
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _statChip('Entrées', _fcfa(_totalEntrees), Colors.green),
                _statChip('Sorties', _fcfa(_totalSorties), Colors.red),
                _statChip('Solde', _fcfa(_totalEntrees - _totalSorties), Colors.blue),
                _statChip('Écritures', '${_items.length}', Colors.purple),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Rechercher…',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', ..._types].map((t) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(t),
                      selected: _typeFilter == t,
                      onSelected: (_) => setState(() => _typeFilter = t),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _load,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 120),
                              Center(child: Text('Aucune écriture')),
                            ],
                          )
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, i) {
                              final j = filtered[i];
                              final type = j['type_ecriture'] ?? j['type_operation'];
                              return Card(
                                margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                child: ListTile(
                                  title: Text(j['libelle']?.toString() ?? type?.toString() ?? 'Écriture'),
                                  subtitle: Text(
                                    '${j['date_operation'] ?? j['date_ecriture'] ?? ''}\nRéf. ${j['reference'] ?? '—'}',
                                  ),
                                  isThreeLine: true,
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(_fcfa(j['montant']), style: const TextStyle(fontWeight: FontWeight.bold)),
                                      if (type != null)
                                        Chip(label: Text(type.toString()), visualDensity: VisualDensity.compact),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, String value, Color color) {
    return Chip(
      avatar: CircleAvatar(backgroundColor: color, radius: 8),
      label: Text('$label: $value'),
    );
  }
}
