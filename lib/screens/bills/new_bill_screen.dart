import 'package:material_ui/material_ui.dart';

import '../../core/database/app_database.dart';

class NewBillScreen extends StatefulWidget {
  final bool isUrdu;

  const NewBillScreen({super.key, required this.isUrdu});

  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen> {
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> products = [];

  int? selectedCustomerId;
  bool isLoading = true;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    loadBillData();
  }

  Future<void> loadBillData() async {
    try {
      final customerList = await AppDatabase.instance.getCustomers();

      final productList = await AppDatabase.instance.getRegularProducts();

      if (!mounted) return;

      setState(() {
        customers = customerList;
        products = productList.map((product) {
          return {...product, 'weightGrams': 0};
        }).toList();

        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoading = false);
      showMessage('Error: $e');
    }
  }

  double getItemAmount(Map<String, dynamic> product) {
    final rate = (product['rate'] as num).toDouble();
    final weight = product['weightGrams'] as int;

    return rate * weight / 1000;
  }

  double get grandTotal {
    return products.fold<double>(
      0,
      (total, product) => total + getItemAmount(product),
    );
  }

  void changeWeight(int index, int change) {
    setState(() {
      final currentWeight = products[index]['weightGrams'] as int;

      final newWeight = currentWeight + change;

      if (newWeight >= 0) {
        products[index]['weightGrams'] = newWeight;
      }
    });
  }

  String formatAmount(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> saveNewBill() async {
    if (selectedCustomerId == null) {
      showMessage(
        widget.isUrdu
            ? 'براہ کرم کسٹمر منتخب کریں'
            : 'Please select a customer',
      );
      return;
    }

    final selectedProducts = products.where((product) {
      return (product['weightGrams'] as int) > 0;
    }).toList();

    if (selectedProducts.isEmpty) {
      showMessage(
        widget.isUrdu
            ? 'کم از کم ایک سبزی کا وزن درج کریں'
            : 'Please add at least one product',
      );
      return;
    }

    final customer = customers.firstWhere(
      (item) => item['id'] == selectedCustomerId,
    );

    final billItems = selectedProducts.map((product) {
      final weight = product['weightGrams'] as int;
      final rate = (product['rate'] as num).toDouble();

      return {
        'productId': product['id'],
        'productNameUrdu': product['nameUrdu'],
        'productNameEnglish': product['nameEnglish'],
        'ratePerKg': rate,
        'weightGrams': weight,
        'amount': rate * weight / 1000,
      };
    }).toList();

    setState(() => isSaving = true);

    try {
      final billId = await AppDatabase.instance.saveBill(
        customerId: selectedCustomerId!,
        customerName: customer['name'].toString(),
        totalAmount: grandTotal,
        items: billItems,
      );

      if (!mounted) return;

      setState(() => isSaving = false);

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(widget.isUrdu ? 'بل محفوظ ہوگیا' : 'Bill Saved'),
            content: Text(
              '${widget.isUrdu ? 'بل نمبر' : 'Bill No'}: $billId\n'
              '${widget.isUrdu ? 'کل رقم' : 'Total'}: ${formatAmount(grandTotal)}',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  Navigator.pop(context, true);
                },
                child: Text(widget.isUrdu ? 'ٹھیک ہے' : 'OK'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;

      setState(() => isSaving = false);
      showMessage('Bill save error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final urdu = widget.isUrdu;

    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(title: Text(urdu ? 'نیا بل' : 'New Bill')),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : customers.isEmpty
            ? Center(
                child: Text(
                  urdu ? 'پہلے کسٹمر شامل کریں' : 'Please add a customer first',
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Text(
                          urdu ? 'کسٹمر منتخب کریں' : 'Select Customer',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 10),

                        DropdownButtonFormField<int>(
                          value: selectedCustomerId,
                          isExpanded: true,
                          decoration: InputDecoration(
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            prefixIcon: const Icon(Icons.person),
                          ),
                          hint: Text(
                            urdu ? 'کسٹمر منتخب کریں' : 'Choose customer',
                          ),
                          items: customers.map((customer) {
                            return DropdownMenuItem<int>(
                              value: customer['id'] as int,
                              child: Text(customer['name'].toString()),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedCustomerId = value;
                            });
                          },
                        ),

                        const SizedBox(height: 24),

                        Text(
                          urdu ? 'سبزیوں کی فہرست' : 'Product List',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 10),

                        if (products.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Text(
                              urdu
                                  ? 'کوئی Regular سبزی موجود نہیں۔ پہلے Products میں Regular منتخب کریں۔'
                                  : 'No regular products found. Mark products as Regular in Products & Rates.',
                              textAlign: TextAlign.center,
                            ),
                          ),

                        ...products.asMap().entries.map((entry) {
                          final index = entry.key;
                          final product = entry.value;

                          final weight = product['weightGrams'] as int;
                          final rate = (product['rate'] as num).toDouble();
                          final amount = getItemAmount(product);

                          final productName = urdu
                              ? product['nameUrdu'].toString()
                              : product['nameEnglish'].toString();

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            color: Colors.white,
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          productName,
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Text(
                                        '${formatAmount(rate)} / KG',
                                        style: const TextStyle(
                                          color: Colors.green,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 12),

                                  Row(
                                    children: [
                                      IconButton.filledTonal(
                                        onPressed: weight >= 250
                                            ? () => changeWeight(index, -250)
                                            : null,
                                        icon: const Icon(Icons.remove),
                                      ),

                                      Expanded(
                                        child: Column(
                                          children: [
                                            Text(
                                              '${(weight / 1000).toStringAsFixed(2)} KG',
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              '$weight ${urdu ? 'گرام' : 'grams'}',
                                              style: const TextStyle(
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      IconButton.filled(
                                        onPressed: () =>
                                            changeWeight(index, 250),
                                        icon: const Icon(Icons.add),
                                      ),
                                    ],
                                  ),

                                  const Divider(),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        urdu ? 'رقم' : 'Amount',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        formatAmount(amount),
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.green,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.08),
                          blurRadius: 8,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                urdu ? 'کل بل' : 'Grand Total',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                formatAmount(grandTotal),
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 14),

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: FilledButton.icon(
                              onPressed: isSaving ? null : saveNewBill,
                              icon: isSaving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.save),
                              label: Text(
                                isSaving
                                    ? (urdu ? 'محفوظ ہو رہا ہے' : 'Saving...')
                                    : (urdu ? 'بل محفوظ کریں' : 'Save Bill'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
