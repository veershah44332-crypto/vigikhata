import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';

class ProductsScreen extends StatefulWidget {
  final bool isUrdu;

  const ProductsScreen({super.key, required this.isUrdu});

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  List<Map<String, dynamic>> products = [];
  bool loading = true;
  String searchText = '';

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadProducts();
  }

  Future<void> loadProducts() async {
    final data = await AppDatabase.instance.getProducts();

    if (!mounted) return;

    setState(() {
      products = data;
      loading = false;
    });
  }

  Future<void> showProductDialog({Map<String, dynamic>? product}) async {
    final urduController = TextEditingController(
      text: product?['nameUrdu'] ?? '',
    );
    final englishController = TextEditingController(
      text: product?['nameEnglish'] ?? '',
    );
    final rateController = TextEditingController(
      text: product?['rate']?.toString() ?? '',
    );

    bool regular = (product?['isRegular'] ?? 0) == 1;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                product == null
                    ? (urdu ? 'نئی سبزی شامل کریں' : 'Add New Product')
                    : (urdu ? 'سبزی میں ترمیم کریں' : 'Edit Product'),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: urduController,
                      textDirection: TextDirection.rtl,
                      decoration: InputDecoration(
                        labelText: urdu ? 'اردو نام' : 'Urdu Name',
                        hintText: 'مثلاً آلو',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: englishController,
                      decoration: InputDecoration(
                        labelText: urdu ? 'انگریزی نام' : 'English Name',
                        hintText: 'Example: Potato',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: rateController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: urdu
                            ? 'فی کلو ریٹ (روپے)'
                            : 'Rate per KG (PKR)',
                        prefixText: 'Rs. ',
                        border: const OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: regular,
                      onChanged: (value) {
                        setDialogState(() {
                          regular = value ?? false;
                        });
                      },
                      title: Text(
                        urdu ? 'ریگولر آئٹم بنائیں' : 'Show as Regular Item',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: Text(urdu ? 'واپس' : 'Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final nameUrdu = urduController.text.trim();
                    final nameEnglish = englishController.text.trim();
                    final rate = double.tryParse(rateController.text.trim());

                    if (nameUrdu.isEmpty ||
                        nameEnglish.isEmpty ||
                        rate == null ||
                        rate <= 0) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            urdu
                                ? 'تمام معلومات درست درج کریں'
                                : 'Enter all details correctly',
                          ),
                        ),
                      );
                      return;
                    }

                    if (product == null) {
                      await AppDatabase.instance.addProduct(
                        nameUrdu: nameUrdu,
                        nameEnglish: nameEnglish,
                        rate: rate,
                        isRegular: regular,
                      );
                    } else {
                      await AppDatabase.instance.updateProduct(
                        id: product['id'],
                        nameUrdu: nameUrdu,
                        nameEnglish: nameEnglish,
                        rate: rate,
                        isRegular: regular,
                      );
                    }

                    if (!dialogContext.mounted) return;

                    Navigator.pop(dialogContext);
                    await loadProducts();
                  },
                  child: Text(urdu ? 'محفوظ کریں' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );

    urduController.dispose();
    englishController.dispose();
    rateController.dispose();
  }

  Future<void> deleteProduct(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(urdu ? 'سبزی ہٹائیں؟' : 'Remove Product?'),
        content: Text(
          urdu
              ? 'یہ سبزی فعال فہرست سے ہٹا دی جائے گی۔'
              : 'This product will be removed from the active list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(urdu ? 'نہیں' : 'No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(urdu ? 'ہاں، ہٹائیں' : 'Yes, Remove'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await AppDatabase.instance.deactivateProduct(id);
      await loadProducts();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = products.where((p) {
      final query = searchText.toLowerCase();

      return p['nameUrdu'].toString().contains(query) ||
          p['nameEnglish'].toString().toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: Text(urdu ? 'سبزی اور ریٹ' : 'Products & Rates')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showProductDialog(),
        icon: const Icon(Icons.add),
        label: Text(urdu ? 'نئی سبزی' : 'Add Product'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) {
                setState(() => searchText = value);
              },
              decoration: InputDecoration(
                hintText: urdu ? 'سبزی تلاش کریں...' : 'Search products...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  urdu ? 'تمام سبزیاں' : 'All Products',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('${products.length}'),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                ? Center(
                    child: Text(
                      urdu
                          ? 'کوئی سبزی موجود نہیں۔ نئی سبزی شامل کریں۔'
                          : 'No products found. Add a product.',
                      textAlign: TextAlign.center,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 85),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final p = filtered[index];
                      final regular = p['isRegular'] == 1;

                      return Card(
                        color: Colors.white,
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: Colors.green.shade50,
                            child: const Icon(Icons.eco, color: Colors.green),
                          ),
                          title: Text(
                            p['nameUrdu'],
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p['nameEnglish']),
                              Text(
                                'Rs. ${p['rate']} / KG',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              if (regular)
                                Text(
                                  urdu ? '★ ریگولر آئٹم' : '★ Regular Item',
                                  style: const TextStyle(color: Colors.orange),
                                ),
                            ],
                          ),
                          isThreeLine: true,
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) {
                              if (value == 'edit') {
                                showProductDialog(product: p);
                              } else if (value == 'delete') {
                                deleteProduct(p['id']);
                              }
                            },
                            itemBuilder: (context) => [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(urdu ? 'ترمیم' : 'Edit'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(urdu ? 'ہٹائیں' : 'Remove'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
