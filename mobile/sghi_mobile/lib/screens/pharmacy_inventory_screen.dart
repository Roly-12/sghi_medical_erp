import 'package:flutter/material.dart';
import '../services/api_service.dart';
import '../widgets/app_scaffold.dart';

class PharmacyInventoryScreen extends StatefulWidget {
  const PharmacyInventoryScreen({super.key});

  @override
  State<PharmacyInventoryScreen> createState() =>
      _PharmacyInventoryScreenState();
}

class _PharmacyInventoryScreenState extends State<PharmacyInventoryScreen> {
  final _apiService = ApiService();
  final _searchController = TextEditingController();

  List<dynamic> _products = [];
  bool _isLoading = true;
  String _selectedCategory = 'Tous';

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final products = await _apiService.getPharmacyProducts();
      setState(() {
        _products = products;
      });
    } catch (e) {
      setState(() {});
    }
    setState(() => _isLoading = false);
  }

  List<dynamic> get _filteredProducts {
    var filtered = _products;

    if (_selectedCategory != 'Tous') {
      filtered = filtered
          .where((p) => p['categorie'] == _selectedCategory)
          .toList();
    }

    if (_searchController.text.isNotEmpty) {
      final query = _searchController.text.toLowerCase();
      filtered = filtered
          .where(
            (p) =>
                (p['nom']?.toLowerCase().contains(query) ?? false) ||
                (p['reference']?.toLowerCase().contains(query) ?? false),
          )
          .toList();
    }

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: 'Inventaire Pharmacie',
      variant: 'staff',
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Rechercher un produit...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onChanged: (value) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['Tous', 'Médicaments', 'Consommables', 'Équipements']
                    .map((category) {
                      final isSelected = _selectedCategory == category;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(category),
                          selected: isSelected,
                          onSelected: (selected) {
                            setState(() => _selectedCategory = category);
                          },
                          selectedColor: Colors.indigo,
                        ),
                      );
                    })
                    .toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredProducts.isEmpty
                ? const Center(child: Text('Aucun produit trouvé'))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: _filteredProducts.length,
                    itemBuilder: (context, index) {
                      final product = _filteredProducts[index];
                      return _productCard(product);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _productCard(dynamic product) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    child: ListTile(
      leading: Icon(
        Icons.medication,
        color: _getStockColor(product['quantite_stock']),
      ),
      title: Text(product['nom'] ?? 'Produit inconnu'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Réf: ${product['reference'] ?? 'N/A'}'),
          Text('Catégorie: ${product['categorie'] ?? 'N/A'}'),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                'Stock: ${product['quantite_stock'] ?? 0}',
                style: TextStyle(
                  color: _getStockColor(product['quantite_stock']),
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 16),
              Text('Prix: ${product['prix_vente'] ?? 0} FCFA'),
            ],
          ),
        ],
      ),
      trailing: IconButton(
        icon: const Icon(Icons.edit),
        onPressed: () {
          // TODO: Edit product
        },
      ),
    ),
  );

  Color _getStockColor(int? stock) {
    if (stock == null || stock == 0) return Colors.red;
    if (stock < 10) return Colors.orange;
    return Colors.green;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }
}
