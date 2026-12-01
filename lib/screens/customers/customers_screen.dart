
import 'package:material_ui/material_ui.dart';
import '../../core/database/app_database.dart';

class CustomersScreen extends StatefulWidget {
  final bool isUrdu;

  const CustomersScreen({
    super.key,
    required this.isUrdu,
  });

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  List<Map<String, dynamic>> customers = [];
  bool loading = true;
  String search = '';

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadCustomers();
  }

  Future<void> loadCustomers() async {
    final data = await AppDatabase.instance.getCustomers();

    if (!mounted) return;

    setState(() {
      customers = data;
      loading = false;
    });
  }

  Future<void> showCustomerDialog({
    Map<String, dynamic>? customer,
  }) async {
    final name = TextEditingController(
      text: customer?['name'] ?? '',
    );
    final phone = TextEditingController(
      text: customer?['phone'] ?? '',
    );
    final address = TextEditingController(
      text: customer?['address'] ?? '',
    );
    final balance = TextEditingController(
      text: customer?['openingBalance']?.toString() ?? '0',
    );
    final notes = TextEditingController(
      text: customer?['notes'] ?? '',
    );

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            customer == null
                ? (urdu ? 'نیا گاہک شامل کریں' : 'Add Customer')
                : (urdu ? 'گاہک میں ترمیم' : 'Edit Customer'),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: urdu ? 'گاہک کا نام' : 'Customer Name',
                    prefixIcon: const Icon(Icons.person),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: urdu ? 'موبائل نمبر' : 'Phone Number',
                    prefixIcon: const Icon(Icons.phone),
                    hintText: '03XXXXXXXXX',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: address,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: urdu ? 'پتہ' : 'Address',
                    prefixIcon: const Icon(Icons.location_on),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: balance,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: urdu
                        ? 'پہلے سے بقایا رقم'
                        : 'Opening Balance',
                    prefixText: 'Rs. ',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notes,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText:
                        urdu ? 'اضافی معلومات' : 'Additional Notes',
                    border: const OutlineInputBorder(),
                  ),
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
                final customerName = name.text.trim();
                final opening = double.tryParse(
                  balance.text.trim(),
                );

                if (customerName.isEmpty ||
                    opening == null ||
                    opening < 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        urdu
                            ? 'نام اور بقایا رقم درست درج کریں'
                            : 'Enter a valid name and balance',
                      ),
                    ),
                  );
                  return;
                }

                if (customer == null) {
                  await AppDatabase.instance.addCustomer(
                    name: customerName,
                    phone: phone.text.trim(),
                    address: address.text.trim(),
                    openingBalance: opening,
                    notes: notes.text.trim(),
                  );
                } else {
                  await AppDatabase.instance.updateCustomer(
                    id: customer['id'],
                    name: customerName,
                    phone: phone.text.trim(),
                    address: address.text.trim(),
                    openingBalance: opening,
                    notes: notes.text.trim(),
                  );
                }

                if (!dialogContext.mounted) return;

                Navigator.pop(dialogContext);
                await loadCustomers();
              },
              child: Text(urdu ? 'محفوظ کریں' : 'Save'),
            ),
          ],
        );
      },
    );

    name.dispose();
    phone.dispose();
    address.dispose();
    balance.dispose();
    notes.dispose();
  }

  Future<void> removeCustomer(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(urdu ? 'گاہک ہٹائیں؟' : 'Remove Customer?'),
        content: Text(
          urdu
              ? 'گاہک فعال فہرست سے ہٹ جائے گا۔'
              : 'Customer will be removed from active list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(urdu ? 'نہیں' : 'No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(urdu ? 'ہاں' : 'Yes'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await AppDatabase.instance.deactivateCustomer(id);
      await loadCustomers();
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = customers.where((c) {
      final q = search.toLowerCase();

      return c['name'].toString().toLowerCase().contains(q) ||
          (c['phone'] ?? '').toString().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(urdu ? 'گاہکوں کی فہرست' : 'Customers'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCustomerDialog(),
        icon: const Icon(Icons.person_add),
        label: Text(urdu ? 'نیا گاہک' : 'Add Customer'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              onChanged: (value) {
                setState(() => search = value);
              },
              decoration: InputDecoration(
                hintText: urdu
                    ? 'نام یا نمبر سے تلاش کریں'
                    : 'Search name or phone',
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
                  urdu ? 'تمام گاہک' : 'All Customers',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text('${customers.length}'),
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
                              ? 'ابھی کوئی گاہک موجود نہیں'
                              : 'No customers found',
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          12, 4, 12, 85,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final c = filtered[index];

                          return Card(
                            color: Colors.white,
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.green.shade50,
                                child: const Icon(
                                  Icons.person,
                                  color: Colors.green,
                                ),
                              ),
                              title: Text(
                                c['name'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 17,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    (c['phone'] ?? '').toString(),
                                  ),
                                  Text(
                                    (c['address'] ?? '').toString(),
                                  ),
                                  Text(
                                    '${urdu ? 'ابتدائی بقایا' : 'Opening Balance'}: Rs. ${c['openingBalance']}',
                                    style: const TextStyle(
                                      color: Colors.green,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                              isThreeLine: true,
                              trailing: PopupMenuButton<String>(
                                onSelected: (value) {
                                  if (value == 'edit') {
                                    showCustomerDialog(customer: c);
                                  } else if (value == 'remove') {
                                    removeCustomer(c['id']);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text(urdu ? 'ترمیم' : 'Edit'),
                                  ),
                                  PopupMenuItem(
                                    value: 'remove',
                                    child: Text(
                                      urdu ? 'ہٹائیں' : 'Remove',
                                    ),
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
