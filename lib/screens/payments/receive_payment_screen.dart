
import 'package:material_ui/material_ui.dart';
import '../../core/database/app_database.dart';

class ReceivePaymentScreen extends StatefulWidget {
  final bool isUrdu;

  const ReceivePaymentScreen({
    super.key,
    required this.isUrdu,
  });

  @override
  State<ReceivePaymentScreen> createState() =>
      _ReceivePaymentScreenState();
}

class _ReceivePaymentScreenState extends State<ReceivePaymentScreen> {
  final AppDatabase db = AppDatabase.instance;

  final TextEditingController amountController =
      TextEditingController();

  final TextEditingController noteController =
      TextEditingController();

  List<Map<String, dynamic>> customers = [];

  int? selectedCustomerId;
  double outstandingBalance = 0;

  bool isLoading = true;
  bool isSaving = false;

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadCustomers();
  }

  @override
  void dispose() {
    amountController.dispose();
    noteController.dispose();
    super.dispose();
  }

  Future<void> loadCustomers() async {
    final data = await db.getCustomers();

    if (!mounted) return;

    setState(() {
      customers = data;
      isLoading = false;
    });
  }

  Future<void> selectCustomer(int? customerId) async {
    if (customerId == null) return;

    final balance = await db.getCustomerOutstanding(customerId);

    if (!mounted) return;

    setState(() {
      selectedCustomerId = customerId;
      outstandingBalance = balance;
    });
  }

  String money(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  Future<void> receivePayment() async {
    if (selectedCustomerId == null) {
      showMessage(
        urdu ? 'براہ کرم کسٹمر منتخب کریں' : 'Please select a customer',
      );
      return;
    }

    final amount = double.tryParse(amountController.text.trim());

    if (amount == null || amount <= 0) {
      showMessage(
        urdu ? 'درست رقم درج کریں' : 'Please enter a valid amount',
      );
      return;
    }

    final selectedCustomer = customers.firstWhere(
      (customer) => customer['id'] == selectedCustomerId,
    );

    setState(() {
      isSaving = true;
    });

    try {
      await db.savePayment(
        customerId: selectedCustomerId!,
        customerName: selectedCustomer['name'].toString(),
        amount: amount,
        note: noteController.text.trim().isEmpty
            ? null
            : noteController.text.trim(),
      );

      final newBalance =
          await db.getCustomerOutstanding(selectedCustomerId!);

      if (!mounted) return;

      setState(() {
        outstandingBalance = newBalance;
        amountController.clear();
        noteController.clear();
        isSaving = false;
      });

      showMessage(
        urdu ? 'رقم کامیابی سے وصول ہوگئی' : 'Payment received successfully',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isSaving = false;
      });

      showMessage('Error: $e');
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          urdu ? 'رقم وصولی' : 'Receive Payment',
        ),
        backgroundColor: Colors.green,
        foregroundColor: Colors.white,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : customers.isEmpty
              ? Center(
                  child: Text(
                    urdu
                        ? 'پہلے کسٹمر شامل کریں'
                        : 'Please add a customer first',
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        urdu ? 'کسٹمر منتخب کریں' : 'Select Customer',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      DropdownButtonFormField<int>(
                        value: selectedCustomerId,
                        decoration: InputDecoration(
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          hintText: urdu
                              ? 'کسٹمر منتخب کریں'
                              : 'Choose customer',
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

                      if (selectedCustomerId != null)
                        Card(
                          color: Colors.orange.shade50,
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              children: [
                                Text(
                                  urdu
                                      ? 'موجودہ بقایا رقم'
                                      : 'Current Outstanding Balance',
                                  style: const TextStyle(fontSize: 16),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  money(outstandingBalance),
                                  style: TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.bold,
                                    color: outstandingBalance > 0
                                        ? Colors.red
                                        : Colors.green,
                                  ),
                                ),
                                if (outstandingBalance < 0)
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

                      const SizedBox(height: 20),

                      Text(
                        urdu ? 'وصول شدہ رقم' : 'Received Amount',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          prefixText: 'Rs. ',
                          hintText: urdu
                              ? 'رقم درج کریں'
                              : 'Enter amount',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      Text(
                        urdu ? 'تفصیل / نوٹ' : 'Details / Note',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 8),

                      TextField(
                        controller: noteController,
                        maxLines: 3,
                        decoration: InputDecoration(
                          hintText: urdu
                              ? 'اختیاری تفصیل'
                              : 'Optional note',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),

                      const SizedBox(height: 25),

                      ElevatedButton.icon(
                        onPressed: isSaving ? null : receivePayment,
                        icon: isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.payments),
                        label: Text(
                          isSaving
                              ? (urdu ? 'محفوظ ہو رہا ہے...' : 'Saving...')
                              : (urdu ? 'رقم وصول کریں' : 'Receive Payment'),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          textStyle: const TextStyle(fontSize: 17),
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }
}
