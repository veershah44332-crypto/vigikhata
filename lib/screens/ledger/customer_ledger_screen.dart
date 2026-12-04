import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/database/app_database.dart';

class CustomerLedgerScreen extends StatefulWidget {
  final bool isUrdu;

  const CustomerLedgerScreen({super.key, required this.isUrdu});

  @override
  State<CustomerLedgerScreen> createState() => _CustomerLedgerScreenState();
}

class _CustomerLedgerScreenState extends State<CustomerLedgerScreen> {
  final AppDatabase db = AppDatabase.instance;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> transactions = [];

  int? selectedCustomerId;
  double openingBalance = 0;
  double currentBalance = 0;
  bool isLoading = true;
  bool isSharingPdf = false;

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadCustomers();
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
        final customerExists =
            currentId != null &&
            customers.any((c) => (c['id'] as num).toInt() == currentId);

        await selectCustomer(
          customerExists ? currentId : (customers.first['id'] as num).toInt(),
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
      setState(() => isLoading = false);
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
        (item) => (item['id'] as num).toInt() == customerId,
      );

      final bills = await db.getBills();
      final payments = await db.getCustomerPayments(customerId);
      final customerBills = bills.where(
        (bill) => (bill['customerId'] as num).toInt() == customerId,
      );

      final List<Map<String, dynamic>> entries = [];

      for (final bill in customerBills) {
        entries.add({
          'type': 'bill',
          'id': bill['id'],
          // Database column is totalAmount, not amount.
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

      entries.sort(
        (a, b) =>
            DateTime.parse(a['date'].toString())
                .compareTo(DateTime.parse(b['date'].toString())),
      );

      double balance = (customer['openingBalance'] as num).toDouble();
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
      setState(() => isLoading = false);
      showMessage('Error: $e');
    }
  }

  // SHOW BILL DETAIL DIALOG
  Future<void> showBillDetails(Map<String, dynamic> bill) async {
    try {
      final billId = (bill['id'] as num).toInt();
      final items = await db.getBillItems(billId);
      if (!mounted) return;

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text('${urdu ? 'بل نمبر' : 'Bill No.'} $billId'),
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
                      final rate = (item['ratePerKg'] as num).toDouble();
                      final grams = (item['weightGrams'] as num).toInt();
                      final amount = (item['amount'] as num).toDouble();
                      final isAmountItem = grams == 0 && rate == 0;
                      final weight = isAmountItem
                          ? '-'
                          : grams >= 1000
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
                            Text('${urdu ? 'وزن' : 'Weight'}: $weight'),
                            Text(
                              '${urdu ? 'فی کلو ریٹ' : 'Rate per kg'}: ${isAmountItem ? '-' : money(rate)}',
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
                          money((bill['amount'] as num).toDouble()),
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

  // CREATE AND SHARE FULL CUSTOMER LEDGER PDF
  Future<void> shareLedgerPdf() async {
    if (selectedCustomerId == null || isSharingPdf) return;

    setState(() => isSharingPdf = true);

    try {
      final customer = customers.firstWhere(
        (item) => (item['id'] as num).toInt() == selectedCustomerId,
      );

      final allBills = await db.getBills();
      final customerBills = allBills
          .where(
            (bill) => (bill['customerId'] as num).toInt() == selectedCustomerId,
          )
          .toList();
      final customerPayments = await db.getCustomerPayments(
        selectedCustomerId!,
      );

      customerBills.sort(
        (a, b) =>
            DateTime.parse(a['billDate'].toString())
                .compareTo(DateTime.parse(b['billDate'].toString())),
      );
      customerPayments.sort(
        (a, b) =>
            DateTime.parse(a['paymentDate'].toString())
                .compareTo(DateTime.parse(b['paymentDate'].toString())),
      );

      final prefs = await SharedPreferences.getInstance();
      final savedShopName = prefs.getString('shop_name')?.trim() ?? '';
      final shopName = savedShopName.isNotEmpty
          ? savedShopName
          : (urdu ? 'سبزی کھاتہ' : 'Vigi Khata');
      final shopPhone = prefs.getString('shop_phone')?.trim() ?? '';
      final shopAddress = prefs.getString('shop_address')?.trim() ?? '';
      final currency =
          prefs.getString('shop_currency')?.trim().isNotEmpty == true
          ? prefs.getString('shop_currency')!.trim()
          : 'PKR';

      final fontData = await rootBundle.load(
        'assets/fonts/NotoNaskhArabic-Regular.ttf',
      );
      final urduFont = pw.Font.ttf(fontData);
      final pdf = pw.Document();

      final opening = (customer['openingBalance'] as num).toDouble();
      final totalBills = customerBills.fold<double>(
        0,
        (sum, bill) => sum + (bill['totalAmount'] as num).toDouble(),
      );
      final totalReceived = customerPayments.fold<double>(
        0,
        (sum, payment) => sum + (payment['amount'] as num).toDouble(),
      );
      final outstanding = opening + totalBills - totalReceived;

      String pdfMoney(num value) => '$currency ${value.toStringAsFixed(2)}';
      String pdfDate(dynamic value) {
        final date = DateTime.tryParse(value.toString());
        if (date == null) return value.toString();
        final d = date.day.toString().padLeft(2, '0');
        final m = date.month.toString().padLeft(2, '0');
        final y = date.year.toString();
        final h = date.hour.toString().padLeft(2, '0');
        final min = date.minute.toString().padLeft(2, '0');
        return '$d/$m/$y  $h:$min';
      }

      pw.Widget pdfText(
        String value, {
        double size = 10,
        bool bold = false,
        pw.TextAlign align = pw.TextAlign.left,
        bool forceUrdu = false,
        PdfColor? color,
      }) {
        return pw.Directionality(
          textDirection: (urdu || forceUrdu)
              ? pw.TextDirection.rtl
              : pw.TextDirection.ltr,
          child: pw.Text(
            value,
            textAlign: align,
            style: pw.TextStyle(
              font: urduFont,
              fontSize: size,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color,
            ),
          ),
        );
      }

      pw.TableRow summaryRow(String label, String value, {bool bold = false}) {
        return pw.TableRow(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pdfText(label, bold: bold),
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.all(6),
              child: pdfText(value, bold: bold, align: pw.TextAlign.right),
            ),
          ],
        );
      }

      pw.Widget tableCell(String value, {bool bold = false}) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: pdfText(value, size: 8, bold: bold),
        );
      }

      final content = <pw.Widget>[];

      content.add(
        pw.Center(
          child: pdfText(shopName, size: 21, bold: true, forceUrdu: true),
        ),
      );
      if (shopPhone.isNotEmpty) {
        content.add(
          pw.Center(
            child: pdfText(
              '${urdu ? 'فون نمبر' : 'Phone'}: $shopPhone',
              size: 10,
            ),
          ),
        );
      }
      if (shopAddress.isNotEmpty) {
        content.add(
          pw.Center(
            child: pdfText(
              '${urdu ? 'پتہ' : 'Address'}: $shopAddress',
              size: 10,
            ),
          ),
        );
      }
      content.add(pw.SizedBox(height: 8));
      content.add(pw.Divider());
      content.add(
        pw.Center(
          child: pdfText(
            urdu ? 'کسٹمر کا مکمل کھاتہ' : 'CUSTOMER LEDGER STATEMENT',
            size: 16,
            bold: true,
          ),
        ),
      );
      content.add(pw.SizedBox(height: 10));

      content.add(
        pdfText(
          '${urdu ? 'کسٹمر کا نام' : 'Customer Name'}: ${customer['name']}',
          bold: true,
          size: 11,
        ),
      );
      final phone = (customer['phone'] ?? '').toString().trim();
      final address = (customer['address'] ?? '').toString().trim();
      if (phone.isNotEmpty) {
        content.add(pdfText('${urdu ? 'فون نمبر' : 'Phone'}: $phone'));
      }
      if (address.isNotEmpty) {
        content.add(
          pdfText('${urdu ? 'کسٹمر کا پتہ' : 'Customer Address'}: $address'),
        );
      }
      content.add(
        pdfText(
          '${urdu ? 'رپورٹ کی تاریخ' : 'Statement Date'}: ${pdfDate(DateTime.now().toIso8601String())}',
        ),
      );
      content.add(pw.SizedBox(height: 10));

      content.add(
        pdfText(
          urdu ? 'حساب کا خلاصہ' : 'ACCOUNT SUMMARY',
          size: 13,
          bold: true,
        ),
      );
      content.add(pw.SizedBox(height: 5));
      content.add(
        pw.Table(
          border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(2),
            1: const pw.FlexColumnWidth(1.5),
          },
          children: [
            summaryRow(
              urdu ? 'ابتدائی بقایا' : 'Opening Balance',
              pdfMoney(opening),
            ),
            summaryRow(urdu ? 'کل بل' : 'Total Bills', pdfMoney(totalBills)),
            summaryRow(
              urdu ? 'کل وصول شدہ رقم' : 'Total Received',
              pdfMoney(totalReceived),
            ),
            summaryRow(
              urdu ? 'موجودہ بقایا' : 'Outstanding Balance',
              pdfMoney(outstanding),
              bold: true,
            ),
          ],
        ),
      );
      content.add(pw.SizedBox(height: 14));

      content.add(
        pdfText(
          urdu ? 'بلوں کی مکمل تفصیل' : 'DETAILED BILLS',
          size: 13,
          bold: true,
        ),
      );
      content.add(pw.SizedBox(height: 6));

      if (customerBills.isEmpty) {
        content.add(pdfText(urdu ? 'کوئی بل موجود نہیں' : 'No bills found.'));
      }

      for (final bill in customerBills) {
        final billId = (bill['id'] as num).toInt();
        final billItems = await db.getBillItems(billId);
        final billTotal = (bill['totalAmount'] as num).toDouble();

        content.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(7),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey200,
              border: pw.Border.all(color: PdfColors.grey500, width: 0.5),
            ),
            child: pdfText(
              '${urdu ? 'بل نمبر' : 'Bill No.'} $billId    |    ${urdu ? 'تاریخ' : 'Date'}: ${pdfDate(bill['billDate'])}',
              bold: true,
              size: 10,
            ),
          ),
        );

        if (billItems.isEmpty) {
          content.add(
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 5),
              child: pdfText(
                urdu
                    ? 'اس بل میں اشیاء کی تفصیل موجود نہیں'
                    : 'No item details saved for this bill.',
              ),
            ),
          );
        } else {
          content.add(
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.4),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.4),
                1: const pw.FlexColumnWidth(1.2),
                2: const pw.FlexColumnWidth(1.3),
                3: const pw.FlexColumnWidth(1.4),
              },
              children: [
                pw.TableRow(
                  decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                  children: [
                    tableCell(urdu ? 'اشیاء' : 'Item', bold: true),
                    tableCell(urdu ? 'وزن' : 'Weight', bold: true),
                    tableCell(urdu ? 'ریٹ/کلو' : 'Rate/kg', bold: true),
                    tableCell(urdu ? 'رقم' : 'Amount', bold: true),
                  ],
                ),
                ...billItems.map((item) {
                  final itemName = urdu
                      ? item['productNameUrdu'].toString()
                      : item['productNameEnglish'].toString();
                  final grams = (item['weightGrams'] as num).toInt();
                  final rate = (item['ratePerKg'] as num).toDouble();
                  final isAmountItem = grams == 0 && rate == 0;
                  final weight = isAmountItem
                      ? '-'
                      : grams >= 1000
                      ? '${(grams / 1000).toStringAsFixed(2)} kg'
                      : '$grams g';
                  final amount = (item['amount'] as num).toDouble();
                  return pw.TableRow(
                    children: [
                      tableCell(itemName),
                      tableCell(weight),
                      tableCell(isAmountItem ? '-' : pdfMoney(rate)),
                      tableCell(pdfMoney(amount)),
                    ],
                  );
                }),
              ],
            ),
          );
        }

        content.add(
          pw.Container(
            alignment: pw.Alignment.centerRight,
            padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 7),
            child: pdfText(
              '${urdu ? 'بل کا کل' : 'Bill Total'}: ${pdfMoney(billTotal)}',
              bold: true,
              size: 10,
            ),
          ),
        );
        content.add(pw.SizedBox(height: 8));
      }

      content.add(pw.SizedBox(height: 8));
      content.add(
        pdfText(
          urdu ? 'وصول شدہ ادائیگیوں کی تفصیل' : 'PAYMENT RECEIPTS',
          size: 13,
          bold: true,
        ),
      );
      content.add(pw.SizedBox(height: 6));

      if (customerPayments.isEmpty) {
        content.add(
          pdfText(
            urdu ? 'ابھی کوئی ادائیگی وصول نہیں ہوئی' : 'No payments received.',
          ),
        );
      } else {
        content.add(
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
            columnWidths: {
              0: const pw.FlexColumnWidth(1.8),
              1: const pw.FlexColumnWidth(1.5),
              2: const pw.FlexColumnWidth(2.5),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                children: [
                  tableCell(urdu ? 'تاریخ' : 'Date', bold: true),
                  tableCell(urdu ? 'رقم' : 'Amount', bold: true),
                  tableCell(urdu ? 'نوٹ' : 'Note', bold: true),
                ],
              ),
              ...customerPayments.map(
                (payment) => pw.TableRow(
                  children: [
                    tableCell(pdfDate(payment['paymentDate'])),
                    tableCell(pdfMoney((payment['amount'] as num).toDouble())),
                    tableCell(
                      (payment['note'] ?? '').toString().trim().isEmpty
                          ? '-'
                          : payment['note'].toString(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }

      content.add(pw.SizedBox(height: 14));
      content.add(pw.Divider());
      content.add(
        pdfText(
          '${urdu ? 'آخری بقایا رقم' : 'FINAL OUTSTANDING BALANCE'}: ${pdfMoney(outstanding)}',
          size: 14,
          bold: true,
          color: outstanding > 0 ? PdfColors.red : PdfColors.green,
        ),
      );
      content.add(pw.SizedBox(height: 8));
      content.add(
        pw.Center(
          child: pdfText(
            urdu ? 'آپ کے کاروبار کا شکریہ' : 'Thank you for your business.',
            size: 9,
          ),
        ),
      );

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          theme: pw.ThemeData.withFont(base: urduFont, bold: urduFont),
          build: (context) => content,
          footer: (context) => pw.Container(
            alignment: pw.Alignment.center,
            margin: const pw.EdgeInsets.only(top: 10),
            child: pdfText(
              '${context.pageNumber} / ${context.pagesCount}',
              size: 8,
            ),
          ),
        ),
      );

      final bytes = await pdf.save();
      final safeName = customer['name'].toString().replaceAll(
        RegExp(r'[^a-zA-Z0-9_-]'),
        '_',
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'customer_ledger_${safeName}_$selectedCustomerId.pdf',
      );
    } catch (e) {
      if (mounted) {
        showMessage(
          '${urdu ? 'PDF بنانے میں مسئلہ' : 'Could not create/share PDF'}: $e',
        );
      }
    } finally {
      if (mounted) setState(() => isSharingPdf = false);
    }
  }

  Future<void> deleteCustomerLedger() async {
    final customerId = selectedCustomerId;
    if (customerId == null || currentBalance > 0.000001) return;

    final customer = customers.firstWhere(
      (item) => (item['id'] as num).toInt() == customerId,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          urdu ? 'کسٹمر کا کھاتہ حذف کریں؟' : 'Delete customer ledger?',
        ),
        content: Text(
          urdu
              ? '${customer['name']} کا بقایا ادا ہو چکا ہے۔ اس کسٹمر اور اس کے تمام بل، ادائیگیاں اور کھاتے کا ریکارڈ مستقل حذف ہو جائے گا۔'
              : '${customer['name']} has no outstanding balance. This permanently deletes the customer and all their bills, payments, and ledger history.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(urdu ? 'منسوخ' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(urdu ? 'مستقل حذف کریں' : 'Delete permanently'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await db.deleteSettledCustomerLedger(customerId);
      if (!mounted) return;
      showMessage(
        urdu ? 'کسٹمر کا کھاتہ حذف ہو گیا' : 'Customer ledger deleted',
      );
      await loadCustomers();
    } catch (e) {
      if (!mounted) return;
      showMessage(
        e is StateError
            ? (urdu
                  ? 'کھاتہ حذف نہیں ہو سکتا کیونکہ بقایا رقم موجود ہے'
                  : 'Cannot delete a ledger with an outstanding balance')
            : '${urdu ? 'کھاتہ حذف نہیں ہو سکا' : 'Could not delete ledger'}: $e',
      );
    }
  }

  // MONEY FORMAT
  String money(double amount) => 'Rs. ${amount.toStringAsFixed(2)}';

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
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // MAIN UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(urdu ? 'کسٹمر کھاتہ' : 'Customer Ledger'),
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
                urdu ? 'کوئی کسٹمر موجود نہیں' : 'No customers found',
              ),
            )
          : RefreshIndicator(
              onRefresh: loadCustomers,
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
                    isExpanded: true,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    items: customers
                        .map(
                          (customer) => DropdownMenuItem<int>(
                            value: (customer['id'] as num).toInt(),
                            child: Text(customer['name'].toString()),
                          ),
                        )
                        .toList(),
                    onChanged: selectCustomer,
                  ),
                  const SizedBox(height: 20),
                  if (isLoading)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    Card(
                      color: Colors.orange.shade50,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          children: [
                            Text(
                              urdu ? 'موجودہ بقایا رقم' : 'Current Outstanding',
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
                                style: const TextStyle(color: Colors.green),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Card(
                      child: ListTile(
                        leading: const Icon(
                          Icons.account_balance_wallet,
                          color: Colors.blue,
                        ),
                        title: Text(urdu ? 'ابتدائی بقایا' : 'Opening Balance'),
                        trailing: Text(
                          money(openingBalance),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: isSharingPdf ? null : shareLedgerPdf,
                        icon: isSharingPdf
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.share),
                        label: Text(
                          isSharingPdf
                              ? (urdu
                                    ? 'PDF تیار ہو رہی ہے...'
                                    : 'Preparing PDF...')
                              : (urdu
                                    ? 'مکمل کھاتہ PDF / WhatsApp پر شیئر کریں'
                                    : 'Share Full Ledger PDF / WhatsApp'),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                    if (currentBalance <= 0.000001) ...[
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: deleteCustomerLedger,
                          icon: const Icon(Icons.delete_forever),
                          label: Text(
                            urdu
                                ? 'ادا شدہ کھاتہ حذف کریں'
                                : 'Delete settled ledger',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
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
                    ...transactions.map((entry) {
                      final isBill = entry['type'] == 'bill';
                      final amount = entry['amount'] as double;
                      final balance = entry['balance'] as double;
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          onTap: isBill ? () => showBillDetails(entry) : null,
                          leading: CircleAvatar(
                            backgroundColor: isBill
                                ? Colors.red.shade50
                                : Colors.green.shade50,
                            child: Icon(
                              isBill ? Icons.receipt_long : Icons.payments,
                              color: isBill ? Colors.red : Colors.green,
                            ),
                          ),
                          title: Text(
                            isBill
                                ? '${urdu ? 'بل نمبر' : 'Bill No.'} ${entry['id']}'
                                : (urdu ? 'وصول شدہ رقم' : 'Payment Received'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(formatDate(entry['date'])),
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
                                  padding: const EdgeInsets.only(top: 5),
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
                              color: isBill ? Colors.red : Colors.green,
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
