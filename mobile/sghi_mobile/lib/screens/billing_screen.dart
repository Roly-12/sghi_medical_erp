import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'payement_screen.dart';
import 'pdf_viewer_screen.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _factures = [];
  bool _loading = true;
  bool _isPatient = true;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _isPatient = await AuthService.isPatient();
    await _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _factures = await _api.getFactures();
    } catch (_) {}
    setState(() => _loading = false);
  }

  String _fcfa(num? v) => '${(v ?? 0).toStringAsFixed(0)} FCFA';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isPatient ? 'Mes factures' : 'Facturation'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _factures.isEmpty
                  ? ListView(children: const [SizedBox(height: 120), Center(child: Text('Aucune facture'))])
                  : ListView.builder(
                      itemCount: _factures.length,
                      itemBuilder: (_, i) {
                        final f = _factures[i];
                        final reste = (f['montant_restant'] as num?)?.toDouble() ?? 0;
                        final id = f['id'] as int;
                        final canDownload = f['telechargement_autorise'] == true;
                        return Card(
                          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: ListTile(
                            title: Text(f['numero_facture']?.toString() ?? ''),
                            subtitle: Text(
                              _isPatient
                                  ? '${f['statut']} · ${_fcfa(f['montant_apres_reduction'])}'
                                  : '${f['patient']} · ${f['statut']}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(
                                    Icons.picture_as_pdf,
                                    color: canDownload ? Colors.red : Colors.grey,
                                  ),
                                  tooltip: canDownload
                                      ? 'Télécharger le reçu'
                                      : 'Paiement requis avant téléchargement',
                                  onPressed: canDownload
                                      ? () => Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => PdfViewerScreen(
                                                title: 'Facture ${f['numero_facture']}',
                                                urlPath: _api.getFacturePdfPath(id),
                                              ),
                                            ),
                                          )
                                      : null,
                                ),
                                if (reste > 0 && _isPatient)
                                  TextButton(
                                    onPressed: () async {
                                      await Navigator.push(
                                        context,
                                        MaterialPageRoute(builder: (_) => PaymentScreen(factureId: id)),
                                      );
                                      _load();
                                    },
                                    child: const Text('Payer'),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
    );
  }
}
