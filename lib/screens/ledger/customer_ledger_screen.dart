
import 'package:material_ui/material_ui.dart';
import '../../core/database/app_database.dart';

class CustomerLedgerScreen extends StatefulWidget {
  final bool isUrdu;

  const CustomerLedgerScreen({
    super.key,
    required this.isUrdu,
  });

  @override
  State<CustomerLedgerScreen> createState() =>
      _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  final AppDatabase db = AppDatabase.instance;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> transactions = [];

  int? selectedCustomerId;
  double openingBalance = 0;
  double currentBalance = 0;

  bool isLoading = true;

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadCustomers();
  }

  Future<void> loadCustomers() async {
    final data = await db.getCustomers();

    if (!mounted) return;

    setState(() {
      customers = data;
      isLoading = false;
    });

    if (customers.isNotEmpty) {
      await selectCustomer(customers.first['id'] as int);
    }
  }

  Future<void> selectCustomer(int? customerId) async {
    if (customerId == null) return;

    setState(() {
      isLoading = true;
      selectedCustomerId = customerId;
    });

    try {
      final customer = customers.firstWhere(
        (item) => item['id'] == customerId,
      );

      final bills = await db.getBills();
      final payments = await db.getCustomerPayments(customerId);

      final customerBills = bills.where(
        (bill) => bill['customerId'] == customerId,
      );

      final List<Map<String, dynamic>> entries = [];

      for (final bill in customerBills) {
        entries.add({
          'type': 'bill',
          'id': bill['id'],
          'amount': (bill['totalAmount'] as num).toDouble(),
          'date': bill['billDate'],
        });
      }

      for (final payment in payments) {
        entries.add({
          'type': 'payment',
          'id': payment['id'],
          'amount': (payment['amount'] as num).toDouble(),
          'date': payment['paymentDate'],
          'note': payment['note'],
        });
      }

      entries.sort((a, b) {
        return DateTime.parse(a['date'].toString()).compareTo(
          DateTime.parse(b['date'].toString()),
        );
      });

      double balance =
          (customer['openingBalance'] as num).toDouble();

      final opening = balance;

      for (final entry in entries) {
        if (entry['type'] == 'bill') {
          balance += entry['amount'] as double;
        } else {
          balance -= entry['amount'] as double;
        }

        entry['balance'] = balance;
      }

      if (!mounted) return;

      setState(() {
        openingBalance = opening;
        currentBalance = balance;
        transactions = entries.reversed.toList();
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  String money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  String formatDate(dynamic value) {
    final date = DateTime.tryParse(value.toString());

    if (date == null) return value.toString();

    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$d/$m/$y  $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          urdu ? 'کسٹمر کھاتہ' : 'Customer Ledger',
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: isLoading && customers.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : customers.isEmpty
              ? Center(
                  child: Text(
                    urdu
                        ? 'کوئی کسٹمر موجود نہیں'
                        : 'No customers found',
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    await loadCustomers();
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Text(
                        urdu ? 'کسٹمر منتخب کریں' : 'Select Customer',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),

                      const SizedBox(height: 8),

                      DropdownButtonFormField<int>(
                        value: selectedCustomerId,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: customers.map((customer) {
                          return DropdownMenuItem<int>(
                            value: customer['id'] as int,
                            child: Text(customer['name'].toString()),
                          );
                        }).toList(),
                        onChanged: selectCustomer,
                      ),

                      const SizedBox(height: 20),

                      if (isLoading)
                        const Center(
                          child: CircularProgressIndicator(),
                        )
                      else ...[
                        Card(
                          color: Colors.orange.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              children: [
                                Text(
                                  urdu
                                      ? 'موجودہ بقایا رقم'
                                      : 'Current Outstanding',
                                  style: const TextStyle(fontSize: 16),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  money(currentBalance),
                                  style: TextStyle(
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: currentBalance > 0
                                        ? Colors.red
                                        : Colors.green,
                                  ),
                                ),
                                if (currentBalance < 0)
                                  Text(
                                    urdu
                                        ? 'ایڈوانس رقم'
                                        : 'Customer Advance',
                                    style: const TextStyle(
                                      color: Colors.green,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.account_balance_wallet,
                              color: Colors.blue,
                            ),
                            title: Text(
                              urdu
                                  ? 'ابتدائی بقایا'
                                  : 'Opening Balance',
                            ),
                            trailing: Text(
                              money(openingBalance),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        Text(
                          urdu
                              ? 'لین دین کی تفصیل'
                              : 'Transaction History',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 10),

                        if (transactions.isEmpty)
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Center(
                                child: Text(
                                  urdu
                                      ? 'ابھی کوئی لین دین موجود نہیں'
                                      : 'No transactions found',
                                ),
                              ),
                            ),
                          ),

                        ...transactions.map((entry) {
                          final isBill = entry['type'] == 'bill';
                          final amount = entry['amount'] as double;
                          final balance = entry['balance'] as double;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: isBill
                                    ? Colors.red.shade50
                                    : Colors.green.shade50,
                                child: Icon(
                                  isBill
                                      ? Icons.receipt_long
                                      : Icons.payments,
                                  color: isBill
                                      ? Colors.red
                                      : Colors.green,
                                ),
                              ),
                              title: Text(
                                isBill
                                    ? (urdu ? 'بل' : 'Bill')
                                    : (urdu
                                        ? 'وصول شدہ رقم'
                                        : 'Payment Received'),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment:
                                    CrossAxisAlignment.start,
                                children: [
                                  Text(formatDate(entry['date'])),
                                  if (entry['note'] != null &&
                                      entry['note'].toString().isNotEmpty)
                                    Text(entry['note'].toString()),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${urdu ? 'بقایا' : 'Balance'}: ${money(balance)}',
                                  ),
                                ],
                              ),
                              trailing: Text(
                                '${isBill ? '+' : '-'}${money(amount)}',
                                style: TextStyle(
                                  color: isBill
                                      ? Colors.red
                                      : Colors.green,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              isThreeLine: true,
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
    );
  }
}
