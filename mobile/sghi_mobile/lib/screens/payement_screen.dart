import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../services/api_service.dart';
import '../widgets/password_field.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, this.factureId, this.montant, this.patientNom});

  final int? factureId;
  final double? montant;
  final String? patientNom;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _apiService = ApiService();

  bool _isLoading = true;
  final bool _showWebView = false;
  final String _paymentUrl = '';
  String _selectedMethod = 'mtn';
  String _phoneNumber = '';
  String _confirmationCode = '';
  double _montant = 0;
  String _factureNumero = '';

  final Map<String, dynamic> _paymentMethods = {
    'mtn': {
      'name': 'MTN Mobile Money',
      'icon': Icons.phone_android,
      'color': Colors.yellow,
      'textColor': Colors.black,
      'code': '*182#',
    },
    'airtel': {
      'name': 'Airtel Money',
      'icon': Icons.phone_android,
      'color': Colors.red,
      'textColor': Colors.white,
      'code': '*310#',
    },
    'orange': {
      'name': 'Orange Money',
      'icon': Icons.phone_android,
      'color': Colors.orange,
      'textColor': Colors.white,
      'code': '*144#',
    },
    'card': {
      'name': 'Carte Bancaire',
      'icon': Icons.credit_card,
      'color': Colors.blue,
      'textColor': Colors.white,
    },
  };

  @override
  void initState() {
    super.initState();
    _montant = widget.montant ?? 0;
    _loadFactureDetails();
  }

  Future<void> _loadFactureDetails() async {
    if (widget.factureId != null) {
      try {
        final facture = await _apiService.getFacture(widget.factureId!);
        setState(() {
          _montant = facture['montant_restant'] ?? _montant;
          _factureNumero = facture['numero_facture'] ?? '';
        });
      } catch (e) {
        debugPrint('Erreur chargement facture: $e');
      }
    }
    setState(() => _isLoading = false);
  }

  Future<void> _initiatePayment() async {
    if (_selectedMethod != 'card' && (_phoneNumber.isEmpty || _phoneNumber.length < 9)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Numéro de téléphone invalide')),
      );
      return;
    }
    if (_selectedMethod != 'card' && (_confirmationCode.length != 4)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Code de confirmation requis (4 chiffres)')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final response = await _apiService.initiatePayment(
        method: _selectedMethod,
        phoneNumber: _phoneNumber,
        amount: _montant,
        factureId: widget.factureId,
        codeConfirmation: _confirmationCode.isNotEmpty ? _confirmationCode : null,
      );

      if (response['success'] == true) {
        final sim = response['simulation'] as Map<String, dynamic>?;
        if (sim != null && sim['ussd'] != null) {
          _showPaymentDialog({...response, 'ussd': sim['ussd'], 'message': sim['message']});
        } else {
          _showSuccessDialog();
        }
      } else {
        _showErrorDialog(response['error'] ?? 'Erreur de paiement');
      }
    } catch (e) {
      _showErrorDialog('Erreur de connexion');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showPaymentDialog(Map<String, dynamic> response) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green),
            SizedBox(width: 8),
            Text('Paiement initié'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Code USSD: ${_paymentMethods[_selectedMethod]!['code']}'),
            const SizedBox(height: 8),
            Text('Composez le code sur votre téléphone'),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Montant: ${_montant.toStringAsFixed(0)} FCFA'),
                  Text('Numéro: $_phoneNumber'),
                  Text('Facture: $_factureNumero'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _checkPaymentStatus();
            },
            child: const Text('J\'ai payé'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
        ],
      ),
    );
  }

  Future<void> _checkPaymentStatus() async {
    setState(() => _isLoading = true);
    
    try {
      final status = await _apiService.checkPaymentStatus(widget.factureId);
      if (status['paid'] == true) {
        _showSuccessDialog();
      } else {
        _showErrorDialog('Paiement non confirmé. Réessayez plus tard.');
      }
    } catch (e) {
      _showErrorDialog('Erreur vérification');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.payment, color: Colors.green),
            SizedBox(width: 8),
            Text('Paiement réussi'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, size: 80, color: Colors.green),
            const SizedBox(height: 16),
            Text('${_montant.toStringAsFixed(0)} FCFA payés'),
            const SizedBox(height: 8),
            Text('Facture: $_factureNumero'),
            const SizedBox(height: 8),
            if (widget.patientNom != null)
              Text('Patient: ${widget.patientNom}'),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.pop(context, true); // Retour avec succès
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showErrorDialog(String message) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error, color: Colors.red),
            SizedBox(width: 8),
            Text('Erreur'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Paiement Mobile'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _showWebView
              ? WebViewWidget(
                  controller: WebViewController()
                    ..setJavaScriptMode(JavaScriptMode.unrestricted)
                    ..loadRequest(Uri.parse(_paymentUrl))
                    ..setNavigationDelegate(
                      NavigationDelegate(
                        onPageFinished: (url) {
                          if (url.contains('success') || url.contains('confirmed')) {
                            _showSuccessDialog();
                          }
                        },
                      ),
                    ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Information facture
                      Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              const Text(
                                'Montant à payer',
                                style: TextStyle(color: Colors.grey),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_montant.toStringAsFixed(0)} FCFA',
                                style: const TextStyle(
                                  fontSize: 32,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.indigo,
                                ),
                              ),
                              if (_factureNumero.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    'Facture N° $_factureNumero',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Méthodes de paiement
                      const Text(
                        'Choisissez votre moyen de paiement',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),

                      ..._paymentMethods.entries.map((entry) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(
                              color: _selectedMethod == entry.key
                                  ? (entry.value['color'] as Color)
                                  : Colors.transparent,
                              width: 2,
                            ),
                          ),
                          child: ListTile(
                            onTap: () => setState(() => _selectedMethod = entry.key),
                            title: Text(entry.value['name']),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: (entry.value['color'] as Color).withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                entry.value['icon'] as IconData,
                                color: entry.value['color'] as Color,
                              ),
                            ),
                            trailing: Icon(
                              _selectedMethod == entry.key ? Icons.check_circle : Icons.radio_button_unchecked,
                              color: _selectedMethod == entry.key ? entry.value['color'] as Color : Colors.grey,
                            ),
                          ),
                        );
                      }),

                      const SizedBox(height: 16),

                      // Numéro téléphone
                      if (_selectedMethod != 'card') ...[
                        TextField(
                          decoration: InputDecoration(
                            labelText: 'Numéro de téléphone',
                            hintText: 'Ex: 6XXXXXXXX',
                            prefixIcon: const Icon(Icons.phone),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          keyboardType: TextInputType.phone,
                          onChanged: (value) => _phoneNumber = value,
                        ),
                        const SizedBox(height: 12),
                        PasswordField(
                          labelText: 'Code confirmation (profil)',
                          hintText: '4 chiffres',
                          prefixIcon: const Icon(Icons.lock_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          keyboardType: TextInputType.number,
                          maxLength: 4,
                          onChanged: (value) => _confirmationCode = value,
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Bouton payer
                      ElevatedButton(
                        onPressed: _initiatePayment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _paymentMethods[_selectedMethod]!['color'],
                          foregroundColor: _paymentMethods[_selectedMethod]!['textColor'],
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Payer maintenant',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}