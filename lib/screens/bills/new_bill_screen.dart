
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show TextInputFormatter, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/database/app_database.dart';

class NewBillScreen extends StatefulWidget {
  final bool isUrdu;

  const NewBillScreen({super.key, required this.isUrdu});

  @override
  State<NewBillScreen> createState() => _NewBillScreenState();
}

class _NewBillScreenState extends State<NewBillScreen> {
  final TextEditingController greenMasalaAmountController =
      TextEditingController();

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> products = [];
  List<Map<String, dynamic>> availableProducts = [];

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
      final allProductList = await AppDatabase.instance.getProducts();

      if (!mounted) return;

      setState(() {
        customers = customerList;
        products = productList.map((product) {
          return {...product, 'weightGrams': 0, 'isAmountItem': false};
        }).toList()
          ..add({
            'id': null,
            'nameUrdu': 'گرین مصالحہ',
            'nameEnglish': 'Green Masala',
            'rate': 0.0,
            'weightGrams': 0,
            'isAmountItem': true,
            'amount': 0.0,
            'amountText': '',
          });
        availableProducts = allProductList
            .map((product) => Map<String, dynamic>.from(product))
            .toList();
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      showMessage('Error: $e');
    }
  }

  double getItemAmount(Map<String, dynamic> product) {
    if (product['isAmountItem'] == true) {
      return (product['amount'] as num).toDouble();
    }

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

  Future<void> showAddItemDialog() async {
    final selectableProducts = availableProducts.where((product) {
      return !products.any(
        (item) => item['isAmountItem'] != true && item['id'] == product['id'],
      );
    }).toList();
    final nameController = TextEditingController();
    final rateController = TextEditingController();
    int? selectedProductId;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(
            widget.isUrdu ? 'آئٹم شامل کریں' : 'Add an item',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.isUrdu
                      ? 'موجودہ پروڈکٹ منتخب کریں'
                      : 'Choose an existing product',
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int?>(
                  initialValue: selectedProductId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                  ),
                  hint: Text(widget.isUrdu ? 'پروڈکٹ منتخب کریں' : 'Select product'),
                  items: [
                    for (final product in selectableProducts)
                      DropdownMenuItem<int?>(
                        value: (product['id'] as num).toInt(),
                        child: Text(
                          widget.isUrdu
                              ? product['nameUrdu'].toString()
                              : product['nameEnglish'].toString(),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    setDialogState(() => selectedProductId = value);
                  },
                ),
                const Divider(height: 28),
                Text(
                  widget.isUrdu
                      ? 'یا نیا آئٹم اور فی کلو ریٹ درج کریں'
                      : 'Or enter a custom item and rate per kg',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: widget.isUrdu ? 'آئٹم کا نام' : 'Item name',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: widget.isUrdu
                        ? 'فی کلو ریٹ'
                        : 'Rate per kg',
                    prefixText: 'Rs. ',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(widget.isUrdu ? 'منسوخ' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (selectedProductId != null) {
                  final selected = selectableProducts.firstWhere(
                    (product) =>
                        (product['id'] as num).toInt() == selectedProductId,
                  );
                  Navigator.pop(dialogContext, {
                    'type': 'product',
                    'product': selected,
                  });
                  return;
                }

                final name = nameController.text.trim();
                final rate = double.tryParse(rateController.text.trim());
                if (name.isEmpty || rate == null || rate <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        widget.isUrdu
                            ? 'آئٹم کا نام اور درست ریٹ درج کریں'
                            : 'Enter an item name and a valid rate',
                      ),
                    ),
                  );
                  return;
                }
                Navigator.pop(dialogContext, {
                  'type': 'custom',
                  'name': name,
                  'rate': rate,
                });
              },
              child: Text(widget.isUrdu ? 'شامل کریں' : 'Add item'),
            ),
          ],
        ),
      ),
    );

    nameController.dispose();
    rateController.dispose();
    if (result == null || !mounted) return;

    setState(() {
      if (result['type'] == 'product') {
        final product = Map<String, dynamic>.from(
          result['product'] as Map<String, dynamic>,
        );
        products.insert(products.length - 1, {
          ...product,
          'weightGrams': 0,
          'isAmountItem': false,
        });
      } else {
        final name = result['name'] as String;
        products.insert(products.length - 1, {
          'id': null,
          'nameUrdu': name,
          'nameEnglish': name,
          'rate': result['rate'],
          'weightGrams': 0,
          'isAmountItem': false,
        });
      }
    });
  }

  String formatAmount(double amount) {
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  void dispose() {
    greenMasalaAmountController.dispose();
    super.dispose();
  }

  // CREATE AND SHARE BILL PDF IN URDU OR ENGLISH
  Future<void> shareBillPdf({
    required int billId,
    required Map<String, dynamic> customer,
    required List<Map<String, dynamic>> billItems,
    required double totalAmount,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final shopName = prefs.getString('shop_name')?.trim().isNotEmpty == true
          ? prefs.getString('shop_name')!.trim()
          : (widget.isUrdu ? 'سبزی کھاتہ' : 'Vigi Khata');
      final shopPhone = prefs.getString('shop_phone')?.trim() ?? '';
      final shopAddress = prefs.getString('shop_address')?.trim() ?? '';
      final currency = prefs.getString('shop_currency') ?? 'PKR';

      final fontData = await rootBundle.load(
        'assets/fonts/NotoNaskhArabic-Regular.ttf',
      );
      final urduFont = pw.Font.ttf(fontData);
      final pdf = pw.Document();

      final now = DateTime.now();
      final billDate =
          '${now.day.toString().padLeft(2, '0')}/'
          '${now.month.toString().padLeft(2, '0')}/'
          '${now.year}';

      final urdu = widget.isUrdu;
      final textDirection =
          urdu ? pw.TextDirection.rtl : pw.TextDirection.ltr;

      pw.Widget pdfText(
        String value, {
        double fontSize = 11,
        bool bold = false,
        PdfColor? color,
        pw.TextAlign? align,
      }) {
        return pw.Text(
          value,
          textAlign: align,
          style: pw.TextStyle(
            font: urduFont,
            fontSize: fontSize,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color,
          ),
        );
      }

      pw.Widget tableCell(String value, {bool header = false}) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(8),
          child: pdfText(
            value,
            fontSize: header ? 10 : 9,
            bold: header,
            color: header ? PdfColors.white : PdfColors.black,
            align: pw.TextAlign.center,
          ),
        );
      }

      final tableRows = <pw.TableRow>[
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: PdfColors.green800),
          children: [
            tableCell(urdu ? 'سبزی' : 'Product', header: true),
            tableCell(urdu ? 'وزن' : 'Weight', header: true),
            tableCell(urdu ? 'فی کلو ریٹ' : 'Rate / KG', header: true),
            tableCell(urdu ? 'رقم' : 'Amount', header: true),
          ],
        ),
        ...billItems.map((item) {
          final weight = (item['weightGrams'] as num).toInt();
          final rate = (item['ratePerKg'] as num).toDouble();
          final amount = (item['amount'] as num).toDouble();
          final isAmountItem = weight == 0 && rate == 0;

          final productName = urdu
              ? (item['productNameUrdu']?.toString() ?? '')
              : (item['productNameEnglish']?.toString() ?? '');

          return pw.TableRow(
            children: [
              tableCell(productName),
              tableCell(
                isAmountItem ? '-' : '${(weight / 1000).toStringAsFixed(2)} KG',
              ),
              tableCell(isAmountItem ? '-' : rate.toStringAsFixed(2)),
              tableCell(amount.toStringAsFixed(2)),
            ],
          );
        }),
      ];

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(32),
          theme: pw.ThemeData.withFont(
            base: urduFont,
            bold: urduFont,
          ),
          build: (context) {
            return [
              pw.Directionality(
                textDirection: textDirection,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                  children: [
                    pw.Center(
                      child: pdfText(
                        shopName,
                        fontSize: 26,
                        bold: true,
                        color: PdfColors.green800,
                      ),
                    ),
                    if (shopPhone.isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Center(
                        child: pdfText(
                          '${urdu ? 'فون نمبر' : 'Phone'}: $shopPhone',
                          fontSize: 10,
                        ),
                      ),
                    ],
                    if (shopAddress.isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Center(
                        child: pdfText(
                          '${urdu ? 'پتہ' : 'Address'}: $shopAddress',
                          fontSize: 10,
                          align: pw.TextAlign.center,
                        ),
                      ),
                    ],
                    pw.SizedBox(height: 8),
                    pw.Center(
                      child: pdfText(
                        urdu ? 'سبزیوں کا بل' : 'Vegetable Shop Bill',
                        fontSize: 14,
                      ),
                    ),
                    pw.SizedBox(height: 24),
                    pw.Container(
                      padding: const pw.EdgeInsets.all(12),
                      decoration: pw.BoxDecoration(
                        color: PdfColors.grey100,
                        borderRadius: pw.BorderRadius.circular(8),
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pdfText(
                            '${urdu ? 'بل نمبر' : 'Bill No'}: $billId',
                            fontSize: 12,
                            bold: true,
                          ),
                          pw.SizedBox(height: 6),
                          pdfText(
                            '${urdu ? 'تاریخ' : 'Date'}: $billDate',
                          ),
                          pw.SizedBox(height: 6),
                          pdfText(
                            '${urdu ? 'کسٹمر' : 'Customer'}: ${customer['name'] ?? ''}',
                          ),
                          pw.SizedBox(height: 6),
                          pdfText(
                            '${urdu ? 'فون نمبر' : 'Phone'}: ${customer['phone'] ?? (urdu ? 'موجود نہیں' : 'Not provided')}',
                          ),
                        ],
                      ),
                    ),
                    pw.SizedBox(height: 22),
                    pw.Table(
                      border: pw.TableBorder.all(
                        color: PdfColors.grey400,
                      ),
                      columnWidths: {
                        0: const pw.FlexColumnWidth(2.4),
                        1: const pw.FlexColumnWidth(1.3),
                        2: const pw.FlexColumnWidth(1.5),
                        3: const pw.FlexColumnWidth(1.4),
                      },
                      children: tableRows,
                    ),
                    pw.SizedBox(height: 22),
                    pw.Align(
                      alignment: pw.Alignment.centerRight,
                      child: pw.Container(
                        padding: const pw.EdgeInsets.all(14),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.green50,
                          borderRadius: pw.BorderRadius.circular(8),
                        ),
                        child: pdfText(
                          '${urdu ? 'کل رقم' : 'Grand Total'}: $currency ${totalAmount.toStringAsFixed(2)}',
                          fontSize: 16,
                          bold: true,
                          color: PdfColors.green900,
                        ),
                      ),
                    ),
                    pw.SizedBox(height: 30),
                    pw.Center(
                      child: pdfText(
                        urdu ? 'آپ کا شکریہ!' : 'Thank you for your business!',
                        fontSize: 12,
                        bold: true,
                      ),
                    ),
                  ],
                ),
              ),
            ];
          },
        ),
      );

      final pdfBytes = await pdf.save();

      await Printing.sharePdf(
        bytes: pdfBytes,
        filename: 'Vigi_Khata_Bill_$billId.pdf',
      );
    } catch (e) {
      if (mounted) {
        showMessage(
          '${widget.isUrdu ? 'PDF شیئر کرنے میں مسئلہ' : 'PDF sharing error'}: $e',
        );
      }
    }
  }

  // SAVE BILL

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
      if (product['isAmountItem'] == true) {
        return (product['amount'] as num) > 0;
      }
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
      final isAmountItem = product['isAmountItem'] == true;
      final weight = product['weightGrams'] as int;
      final rate = (product['rate'] as num).toDouble();

      return {
        'productId': product['id'],
        'productNameUrdu': product['nameUrdu'],
        'productNameEnglish': product['nameEnglish'],
        'ratePerKg': rate,
        'weightGrams': weight,
        'amount': isAmountItem
            ? (product['amount'] as num).toDouble()
            : rate * weight / 1000,
      };
    }).toList();

    final billTotal = billItems.fold<double>(
      0,
      (total, item) => total + (item['amount'] as num).toDouble(),
    );

    setState(() => isSaving = true);

    try {
      final billId = await AppDatabase.instance.saveBill(
        customerId: selectedCustomerId!,
        customerName: customer['name'].toString(),
        totalAmount: billTotal,
        items: billItems,
      );

      if (!mounted) return;

      setState(() => isSaving = false);

      showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(
              widget.isUrdu ? 'بل محفوظ ہوگیا' : 'Bill Saved',
            ),
            content: Text(
              '${widget.isUrdu ? 'بل نمبر' : 'Bill No'}: $billId\n'
              '${widget.isUrdu ? 'کسٹمر' : 'Customer'}: ${customer['name']}\n'
              '${widget.isUrdu ? 'کل رقم' : 'Total'}: ${formatAmount(billTotal)}',
            ),
            actions: [
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(dialogContext);

                  shareBillPdf(
                    billId: billId,
                    customer: customer,
                    billItems: billItems,
                    totalAmount: billTotal,
                  );
                },
                icon: const Icon(Icons.picture_as_pdf),
                label: Text(
                  widget.isUrdu
                      ? 'PDF شیئر کریں'
                      : 'Share Bill PDF',
                ),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                  Navigator.pop(context, true);
                },
                child: Text(
                  widget.isUrdu ? 'ٹھیک ہے' : 'Done',
                ),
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
        appBar: AppBar(
          title: Text(urdu ? 'نیا بل' : 'New Bill'),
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
                : Column(
                    children: [
                      Expanded(
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            Text(
                              urdu
                                  ? 'کسٹمر منتخب کریں'
                                  : 'Select Customer',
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
                                urdu
                                    ? 'کسٹمر منتخب کریں'
                                    : 'Choose customer',
                              ),
                              items: customers.map((customer) {
                                return DropdownMenuItem<int>(
                                  value: customer['id'] as int,
                                  child: Text(
                                    customer['name'].toString(),
                                  ),
                                );
                              }).toList(),
                              onChanged: (value) {
                                setState(() {
                                  selectedCustomerId = value;
                                });
                              },
                            ),

                            const SizedBox(height: 12),

                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    urdu ? 'آئٹمز کی فہرست' : 'Bill items',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  onPressed: showAddItemDialog,
                                  icon: const Icon(Icons.add, size: 19),
                                  label: Text(
                                    urdu ? 'آئٹم شامل کریں' : 'Add item',
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 6),

                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    crossAxisSpacing: 8,
                                    mainAxisSpacing: 8,
                                    mainAxisExtent: 128,
                                  ),
                              itemCount: products.length,
                              itemBuilder: (context, index) {
                                final product = products[index];
                                final isAmountItem =
                                    product['isAmountItem'] == true;
                                final weight =
                                    product['weightGrams'] as int;
                                final rate =
                                    (product['rate'] as num).toDouble();
                                final amount = getItemAmount(product);
                                final productName = urdu
                                    ? product['nameUrdu'].toString()
                                    : product['nameEnglish'].toString();

                                return Card(
                                  key: ValueKey(
                                    isAmountItem
                                        ? 'green-masala'
                                        : 'product-${product['id'] ?? product['nameEnglish']}',
                                  ),
                                  margin: EdgeInsets.zero,
                                  color: Colors.white,
                                  child: Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Text(
                                          productName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          isAmountItem
                                              ? (urdu
                                                    ? 'اپنی مرضی کی رقم'
                                                    : 'Enter any amount')
                                              : '${formatAmount(rate)} / KG',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Colors.green,
                                            fontSize: 11,
                                          ),
                                        ),
                                        const Spacer(),
                                        if (isAmountItem)
                                          TextField(
                                            controller:
                                                greenMasalaAmountController,
                                            keyboardType:
                                                const TextInputType.numberWithOptions(
                                                  decimal: true,
                                                ),
                                            inputFormatters: [
                                              TextInputFormatter.withFunction(
                                                (oldValue, newValue) {
                                                  return RegExp(
                                                            r'^\d*\.?\d{0,2}$',
                                                          )
                                                          .hasMatch(
                                                            newValue.text,
                                                          )
                                                      ? newValue
                                                      : oldValue;
                                                },
                                              ),
                                            ],
                                            decoration: InputDecoration(
                                              prefixText: 'Rs. ',
                                              hintText: urdu
                                                  ? 'رقم'
                                                  : 'Amount',
                                              isDense: true,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 9,
                                                  ),
                                              border:
                                                  const OutlineInputBorder(),
                                            ),
                                            onChanged: (value) {
                                              setState(() {
                                                product['amountText'] = value;
                                                product['amount'] =
                                                    double.tryParse(value) ??
                                                    0.0;
                                              });
                                            },
                                          )
                                        else
                                          Row(
                                            children: [
                                              SizedBox(
                                                width: 32,
                                                height: 34,
                                                child: IconButton.filledTonal(
                                                  padding: EdgeInsets.zero,
                                                  onPressed: weight >= 250
                                                      ? () => changeWeight(
                                                          index,
                                                          -250,
                                                        )
                                                      : null,
                                                  icon: const Icon(
                                                    Icons.remove,
                                                    size: 18,
                                                  ),
                                                ),
                                              ),
                                              Expanded(
                                                child: Column(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Text(
                                                      '${(weight / 1000).toStringAsFixed(2)} KG',
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                    Text(
                                                      formatAmount(amount),
                                                      maxLines: 1,
                                                      style: const TextStyle(
                                                        color: Colors.green,
                                                        fontSize: 11,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              SizedBox(
                                                width: 32,
                                                height: 34,
                                                child: IconButton.filled(
                                                  padding: EdgeInsets.zero,
                                                  onPressed: () =>
                                                      changeWeight(index, 250),
                                                  icon: const Icon(
                                                    Icons.add,
                                                    size: 18,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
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
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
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
                                  onPressed:
                                      isSaving ? null : saveNewBill,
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
                                        ? (urdu
                                            ? 'محفوظ ہو رہا ہے'
                                            : 'Saving...')
                                        : (urdu
                                            ? 'بل محفوظ کریں'
                                            : 'Save Bill'),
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
