import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class ComptablePaiementsScreen extends StatefulWidget {
  const ComptablePaiementsScreen({super.key});

  @override
  State<ComptablePaiementsScreen> createState() => _ComptablePaiementsScreenState();
}

class _ComptablePaiementsScreenState extends State<ComptablePaiementsScreen> {
  final _api = ApiService();
  List<dynamic> _factures = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _fcfa(num? v) => '${(v ?? 0).toStringAsFixed(0)} FCFA';

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _factures = await _api.getFactures();
    } catch (_) {
      _factures = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _encaisser(Map<String, dynamic> f) async {
    final reste = (f['montant_restant'] as num?)?.toDouble() ?? 0;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Paiement espèces'),
        content: Text('Confirmer l\'encaissement de ${_fcfa(reste)} pour ${f['numero_facture']}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Confirmer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.initiatePayment(method: 'ESPECES', phoneNumber: '', amount: reste, factureId: f['id'] as int);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paiement enregistré')));
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _factures.where((f) => ((f['montant_restant'] as num?) ?? 0) > 0).toList();
    return AppScaffold(
      title: 'Paiements espèces',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: pending.isEmpty
                  ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Aucune facture en attente'))])
                  : ListView.builder(
                      itemCount: pending.length,
                      itemBuilder: (_, i) {
                        final f = pending[i] as Map<String, dynamic>;
                        return ListTile(
                          title: Text('${f['numero_facture']}'),
                          subtitle: Text('${f['patient']} — ${_fcfa((f['montant_restant'] as num?)?.toDouble())}'),
                          trailing: FilledButton(
                            onPressed: () => _encaisser(f),
                            child: const Text('Encaisser'),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
