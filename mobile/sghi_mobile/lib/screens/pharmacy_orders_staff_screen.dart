import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class PharmacyOrdersStaffScreen extends StatefulWidget {
  const PharmacyOrdersStaffScreen({super.key});

  @override
  State<PharmacyOrdersStaffScreen> createState() =>
      _PharmacyOrdersStaffScreenState();
}

class _PharmacyOrdersStaffScreenState extends State<PharmacyOrdersStaffScreen> {
  final _apiService = ApiService();

  List<dynamic> _orders = [];
  bool _isLoading = true;
  String _selectedFilter = 'Tous';

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _isLoading = true);
    try {
      final orders = await _apiService.getStaffPharmacyOrders(
        statut: _selectedFilter == 'Tous' ? null : _selectedFilter,
      );
      setState(() {
        _orders = orders;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  Future<void> _confirmOrder(dynamic order) async {
    try {
      await _apiService.confirmPharmacyOrder(order['id']);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Commande confirmée')));
      _loadOrders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur lors de la confirmation')),
      );
    }
  }

  Future<void> _cancelOrder(dynamic order) async {
    try {
      await _apiService.cancelPharmacyOrder(
        order['id'],
        motif: 'Annulé par le staff',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Commande annulée')));
      _loadOrders();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Erreur lors de l\'annulation')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Commandes Pharmacie',
      variant: 'staff',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children:
                    [
                      'Tous',
                      'EN_ATTENTE',
                      'CONFIRMEE',
                      'ANNULEE',
                      'FACTUREE',
                    ].map((filter) {
                      final isSelected = _selectedFilter == filter;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(filter),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() => _selectedFilter = filter);
                            _loadOrders();
                          },
                          selectedColor: Colors.indigo,
                        ),
                      );
                    }).toList(),
              ),
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _orders.isEmpty
                ? const Center(child: Text('Aucune commande'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _orders.length,
                    itemBuilder: (context, index) {
                      final order = _orders[index];
                      return _orderCard(order);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _orderCard(dynamic order) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ExpansionTile(
      leading: Icon(
        _getStatusIcon(order['statut']),
        color: _getStatusColor(order['statut']),
      ),
      title: Text(order['patient'] ?? 'Patient inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Montant: ${order['montant_total'] ?? 0} FCFA'),
          Text(order['created_at'] ?? ''),
        ],
      ),
      trailing: Chip(
        label: Text(order['statut'] ?? ''),
        backgroundColor: _getStatusColor(
          order['statut'],
        ).withValues(alpha: 0.1),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Détails de la commande:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (order['lignes'] != null)
                ...List.generate(
                  (order['lignes'] as List).length,
                  (i) => Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(order['lignes'][i]['produit'] ?? 'Produit'),
                        Text('x${order['lignes'][i]['quantite'] ?? 0}'),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              if (order['statut'] == 'EN_ATTENTE')
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _confirmOrder(order),
                        icon: const Icon(Icons.check),
                        label: const Text('Confirmer'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _cancelOrder(order),
                        icon: const Icon(Icons.cancel),
                        label: const Text('Annuler'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    ),
  );

  IconData _getStatusIcon(String? statut) {
    switch (statut) {
      case 'EN_ATTENTE':
        return Icons.pending;
      case 'CONFIRMEE':
        return Icons.check_circle;
      case 'ANNULEE':
        return Icons.cancel;
      case 'FACTUREE':
        return Icons.receipt;
      default:
        return Icons.shopping_cart;
    }
  }

  Color _getStatusColor(String? statut) {
    switch (statut) {
      case 'EN_ATTENTE':
        return Colors.orange;
      case 'CONFIRMEE':
        return Colors.green;
      case 'ANNULEE':
        return Colors.red;
      case 'FACTUREE':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}
