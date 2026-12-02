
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

  @override
  void dispose() {
    super.dispose();
  }

  // LOAD CUSTOMERS

  Future<void> loadCustomers() async {
    try {
      final data = await db.getCustomers();

      if (!mounted) return;

      setState(() {
        customers = data;
        isLoading = false;
      });

      if (customers.isNotEmpty) {
        final currentId = selectedCustomerId;

        final customerExists = currentId != null &&
            customers.any((c) => c['id'] == currentId);

        await selectCustomer(
          customerExists ? currentId : customers.first['id'] as int,
        );
      } else {
        setState(() {
          selectedCustomerId = null;
          transactions = [];
          openingBalance = 0;
          currentBalance = 0;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Error: $e');
    }
  }

  // SELECT CUSTOMER AND LOAD LEDGER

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

      // ADD BILLS

      for (final bill in customerBills) {
        entries.add({
          'type': 'bill',
          'id': bill['id'],
          'amount': (bill['totalAmount'] as num).toDouble(),
          'date': bill['billDate'],
        });
      }

      // ADD PAYMENTS

      for (final payment in payments) {
        entries.add({
          'type': 'payment',
          'id': payment['id'],
          'amount': (payment['amount'] as num).toDouble(),
          'date': payment['paymentDate'],
          'note': payment['note'],
        });
      }

      // SORT BY DATE

      entries.sort((a, b) {
        return DateTime.parse(a['date'].toString()).compareTo(
          DateTime.parse(b['date'].toString()),
        );
      });

      // CALCULATE RUNNING BALANCE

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

      showMessage('Error: $e');
    }
  }

  // BILL DETAIL DIALOG

  Future<void> showBillDetails(
    Map<String, dynamic> bill,
  ) async {
    try {
      final items = await db.getBillItems(bill['id'] as int);

      if (!mounted) return;

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(
              '${urdu ? 'بل نمبر' : 'Bill No.'} ${bill['id']}',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${urdu ? 'تاریخ' : 'Date'}: ${formatDate(bill['date'])}',
                    ),

                    const Divider(height: 25),

                    Text(
                      urdu ? 'خریدی گئی اشیاء' : 'Purchased Items',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 12),

                    if (items.isEmpty)
                      Text(
                        urdu
                            ? 'اس بل میں اشیاء کی تفصیل موجود نہیں'
                            : 'No item details found for this bill',
                      ),

                    ...items.map((item) {
                      final name = urdu
                          ? item['productNameUrdu'].toString()
                          : item['productNameEnglish'].toString();

                      final rate =
                          (item['ratePerKg'] as num).toDouble();

                      final grams =
                          (item['weightGrams'] as num).toInt();

                      final amount =
                          (item['amount'] as num).toDouble();

                      final weight = grams >= 1000
                          ? '${(grams / 1000).toStringAsFixed(2)} kg'
                          : '$grams g';

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),

                            const SizedBox(height: 5),

                            Text(
                              '${urdu ? 'وزن' : 'Weight'}: $weight',
                            ),

                            Text(
                              '${urdu ? 'فی کلو ریٹ' : 'Rate per kg'}: ${money(rate)}',
                            ),

                            Text(
                              '${urdu ? 'رقم' : 'Amount'}: ${money(amount)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),

                            const Divider(),
                          ],
                        ),
                      );
                    }),

                    const SizedBox(height: 8),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          urdu ? 'کل بل' : 'Bill Total',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        Text(
                          money(
                            (bill['amount'] as num).toDouble(),
                          ),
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
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(urdu ? 'بند کریں' : 'Close'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      if (!mounted) return;
      showMessage('Error: $e');
    }
  }

  // MONEY FORMAT

  String money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  // DATE FORMAT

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

  // SHOW MESSAGE

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // MAIN UI

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          urdu ? 'کسٹمر کھاتہ' : 'Customer Ledger',
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            onPressed: loadCustomers,
            icon: const Icon(Icons.refresh),
            tooltip: urdu ? 'تازہ کریں' : 'Refresh',
          ),
        ],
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
                  onRefresh: loadCustomers,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // CUSTOMER DROPDOWN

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
                        isExpanded: true,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        items: customers.map((customer) {
                          return DropdownMenuItem<int>(
                            value: customer['id'] as int,
                            child: Text(
                              customer['name'].toString(),
                            ),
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
                        // OUTSTANDING BALANCE

                        Card(
                          color: Colors.orange.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(18),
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
                                        ? 'کسٹمر کی ایڈوانس رقم'
                                        : 'Customer Advance',
                                    style: const TextStyle(
                                      color: Colors.green,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // OPENING BALANCE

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

                        const SizedBox(height: 20),

                        // TRANSACTION HISTORY

                        Text(
                          urdu
                              ? 'لین دین کی مکمل تفصیل'
                              : 'Complete Transaction History',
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

                        // TRANSACTION CARDS

                        ...transactions.map((entry) {
                          final isBill = entry['type'] == 'bill';

                          final amount =
                              entry['amount'] as double;

                          final balance =
                              entry['balance'] as double;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 10),

                            child: ListTile(
                              onTap: isBill
                                  ? () => showBillDetails(entry)
                                  : null,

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
                                    ? '${urdu ? 'بل نمبر' : 'Bill No.'} ${entry['id']}'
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
                                  Text(
                                    formatDate(entry['date']),
                                  ),

                                  if (entry['note'] != null &&
                                      entry['note'].toString().isNotEmpty)
                                    Text(
                                      '${urdu ? 'نوٹ' : 'Note'}: ${entry['note']}',
                                    ),

                                  const SizedBox(height: 5),

                                  Text(
                                    '${urdu ? 'لین دین کے بعد بقایا' : 'Balance after transaction'}: ${money(balance)}',
                                  ),

                                  if (isBill)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 5,
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.visibility,
                                            size: 15,
                                            color: Colors.blue,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            urdu
                                                ? 'اشیاء کی تفصیل دیکھنے کے لیے کلک کریں'
                                                : 'Tap to view bill items',
                                            style: const TextStyle(
                                              color: Colors.blue,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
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
