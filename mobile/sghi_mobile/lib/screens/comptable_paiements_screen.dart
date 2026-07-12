import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../utils/parse_id.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/password_field.dart';

/// Enregistrement paiements — aligné sur `ComptablePaiements.vue`.
class ComptablePaiementsScreen extends StatefulWidget {
  const ComptablePaiementsScreen({super.key});

  @override
  State<ComptablePaiementsScreen> createState() => _ComptablePaiementsScreenState();
}

class _ComptablePaiementsScreenState extends State<ComptablePaiementsScreen> {
  final _api = ApiService();
  List<Map<String, dynamic>> _factures = [];
  bool _loading = true;

  static const _modes = [
    ('ESPECES', 'Paiement', Colors.blue),
    ('CARTE', 'Carte', Colors.blueGrey),
    ('VIREMENT', 'Virement', Colors.teal),
    ('MOBILE', 'Mobile', Colors.purple),
  ];

  String _fcfa(num? v) => '${(v ?? 0).toStringAsFixed(0)} FCFA';

  double _montantReste(Map<String, dynamic> f) {
    final v = f['montant_restant'];
    if (v is num) return v.toDouble();
    return double.tryParse(v?.toString() ?? '') ?? 0;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _factures = await _api.getFactures();
    } catch (_) {
      _factures = [];
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _openModal({Map<String, dynamic>? facture, String mode = 'ESPECES'}) async {
    final pending = _factures.where((f) => _montantReste(f) > 0).toList();
    if (pending.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aucune facture en attente')),
        );
      }
      return;
    }

    Map<String, dynamic>? selected = facture ?? pending.first;
    final montantCtrl = TextEditingController(
      text: _montantReste(selected).toStringAsFixed(0),
    );
    final telCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final cardCtrl = TextEditingController();
    final expMonthCtrl = TextEditingController();
    final expYearCtrl = TextEditingController();
    final cvvCtrl = TextEditingController();
    final ibanCtrl = TextEditingController();
    final bicCtrl = TextEditingController();
    final refCtrl = TextEditingController();
    String operateur = 'MTN';
    String currentMode = mode;
    bool submitting = false;

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            final title = switch (currentMode) {
              'CARTE' => 'Paiement carte',
              'VIREMENT' => 'Paiement virement',
              'MOBILE' => 'Paiement mobile',
              _ => 'Paiement espèces',
            };

            Future<void> submit() async {
              if (selected == null) return;
              final montant = double.tryParse(montantCtrl.text.trim()) ?? 0;
              if (montant <= 0) return;

              final messenger = ScaffoldMessenger.of(context);
              setModal(() => submitting = true);
              try {
                Map<String, dynamic>? details;
                String reference = currentMode;
                String? code;
                String phone = telCtrl.text.trim();

                if (currentMode == 'CARTE') {
                  final digits = cardCtrl.text.replaceAll(RegExp(r'\s+'), '');
                  if (digits.length < 13) throw StateError('invalid');
                  reference = 'CARTE-${digits.substring(digits.length - 4)}';
                  details = {
                    'card_last4': digits.substring(digits.length - 4),
                    'exp_month': expMonthCtrl.text.trim(),
                    'exp_year': expYearCtrl.text.trim(),
                  };
                } else if (currentMode == 'VIREMENT') {
                  if (ibanCtrl.text.trim().isEmpty) throw StateError('invalid');
                  reference = refCtrl.text.trim().isNotEmpty ? refCtrl.text.trim() : 'VIREMENT';
                  details = {
                    'iban': ibanCtrl.text.trim(),
                    'bic': bicCtrl.text.trim(),
                    'reference': refCtrl.text.trim(),
                  };
                } else if (currentMode == 'MOBILE') {
                  reference = phone;
                  code = codeCtrl.text.trim();
                }

                await _api.initiatePayment(
                  method: currentMode == 'MOBILE' ? operateur : currentMode,
                  phoneNumber: reference,
                  amount: montant,
                  factureId: parseIdOrThrow(selected!['id']),
                  codeConfirmation: code,
                  paymentDetails: details,
                );
                if (!context.mounted) return;
                Navigator.pop(ctx);
                messenger.showSnackBar(
                  const SnackBar(content: Text('Paiement enregistré')),
                );
                _load();
              } catch (_) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(content: Text('Impossible d\'enregistrer le paiement')),
                  );
                }
              } finally {
                if (ctx.mounted) setModal(() => submitting = false);
              }
            }

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title, style: Theme.of(ctx).textTheme.titleLarge),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey(parseId(selected!['id'])),
                      initialValue: parseId(selected!['id']),
                      decoration: const InputDecoration(labelText: 'Facture'),
                      items: pending
                          .map(
                            (f) => DropdownMenuItem(
                              value: parseId(f['id']),
                              child: Text(
                                '${f['numero_facture']} — ${f['patient']} (${_fcfa(_montantReste(f))})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (id) {
                        setModal(() {
                          selected = pending.firstWhere((f) => parseId(f['id']) == id);
                          montantCtrl.text = _montantReste(selected!).toStringAsFixed(0);
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: montantCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Montant (FCFA)'),
                    ),
                    if (currentMode == 'MOBILE') ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Reçu de consultation obligatoire pour les paiements mobiles.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: telCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Téléphone'),
                      ),
                      DropdownButtonFormField<String>(
                        key: ValueKey(operateur),
                        initialValue: operateur,
                        decoration: const InputDecoration(labelText: 'Opérateur'),
                        items: const [
                          DropdownMenuItem(value: 'MTN', child: Text('MTN Mobile Money')),
                          DropdownMenuItem(value: 'AIRTEL', child: Text('Airtel Money')),
                          DropdownMenuItem(value: 'ORANGE', child: Text('Orange Money')),
                        ],
                        onChanged: (v) => setModal(() => operateur = v ?? 'MTN'),
                      ),
                      PasswordField(
                        controller: codeCtrl,
                        labelText: 'Code confirmation (4 chiffres)',
                        maxLength: 4,
                      ),
                    ],
                    if (currentMode == 'CARTE') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: cardCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Numéro de carte'),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: expMonthCtrl,
                              decoration: const InputDecoration(labelText: 'Mois (MM)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: expYearCtrl,
                              decoration: const InputDecoration(labelText: 'Année (AA)'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: PasswordField(
                              controller: cvvCtrl,
                              labelText: 'CVV',
                              maxLength: 4,
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (currentMode == 'VIREMENT') ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: ibanCtrl,
                        decoration: const InputDecoration(labelText: 'IBAN / compte'),
                      ),
                      TextField(
                        controller: bicCtrl,
                        decoration: const InputDecoration(labelText: 'BIC (optionnel)'),
                      ),
                      TextField(
                        controller: refCtrl,
                        decoration: const InputDecoration(labelText: 'Référence virement'),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: submitting ? null : submit,
                      child: Text(submitting ? 'Enregistrement…' : 'Enregistrer'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    montantCtrl.dispose();
    telCtrl.dispose();
    codeCtrl.dispose();
    cardCtrl.dispose();
    expMonthCtrl.dispose();
    expYearCtrl.dispose();
    cvvCtrl.dispose();
    ibanCtrl.dispose();
    bicCtrl.dispose();
    refCtrl.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _factures.where((f) => _montantReste(f) > 0).toList();
    return AppScaffold(
      title: 'Enregistrement des paiements',
      variant: 'staff',
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  const Text(
                    'Ajouter une transaction',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Choisissez un mode de paiement pour enregistrer rapidement.',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _modes
                        .map(
                          (m) => ActionChip(
                            label: Text('+ ${m.$2}'),
                            backgroundColor: m.$3.withValues(alpha: 0.15),
                            onPressed: () => _openModal(mode: m.$1),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Factures en attente',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  if (pending.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: Text('Aucune facture en attente de paiement')),
                    )
                  else
                    ...pending.map(
                      (f) => Card(
                        child: ListTile(
                          title: Text(f['numero_facture']?.toString() ?? '—'),
                          subtitle: Text('${f['patient']} — reste ${_fcfa(_montantReste(f))}'),
                          trailing: FilledButton(
                            onPressed: () => _openModal(facture: f),
                            child: const Text('Enregistrer'),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}
