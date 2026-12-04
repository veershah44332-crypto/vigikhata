import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/database/app_database.dart';

enum ReportPeriod { today, last7Days, thisMonth, allTime }

class ReportsScreen extends StatefulWidget {
  final bool isUrdu;

  const ReportsScreen({super.key, required this.isUrdu});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final AppDatabase db = AppDatabase.instance;

  ReportPeriod selectedPeriod = ReportPeriod.today;

  bool isLoading = true;
  bool isPrintingPdf = false;
  String? errorMessage;

  List<Map<String, dynamic>> allBills = [];
  List<Map<String, dynamic>> allPayments = [];

  double totalSales = 0;
  double totalPayments = 0;
  int totalBills = 0;

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadReports();
  }

  Future<void> loadReports() async {
    setState(() {
      isLoading = true;
      errorMessage = null;
    });

    try {
      // تمام بل حاصل کریں
      final bills = await db.getBills();

      final payments = await db.getPayments();

      if (!mounted) return;

      setState(() {
        allBills = bills
            .map((bill) => Map<String, dynamic>.from(bill))
            .toList();

        allPayments = payments
            .map((payment) => Map<String, dynamic>.from(payment))
            .toList();

        isLoading = false;
      });

      calculateReports();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        errorMessage = e.toString();
      });
    }
  }

  DateTime? parseDate(dynamic value) {
    if (value == null) return null;

    try {
      return DateTime.parse(value.toString()).toLocal();
    } catch (_) {
      return null;
    }
  }

  bool isInSelectedPeriod(DateTime? date) {
    if (date == null) return false;

    final now = DateTime.now();

    switch (selectedPeriod) {
      case ReportPeriod.today:
        return date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;

      case ReportPeriod.last7Days:
        final start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6));

        final end = DateTime(now.year, now.month, now.day + 1);

        return !date.isBefore(start) && date.isBefore(end);

      case ReportPeriod.thisMonth:
        return date.year == now.year && date.month == now.month;

      case ReportPeriod.allTime:
        return true;
    }
  }

  void calculateReports() {
    final filteredBills = allBills.where((bill) {
      final date = parseDate(bill['billDate']);
      return isInSelectedPeriod(date);
    }).toList();

    final filteredPayments = allPayments.where((payment) {
      final date = parseDate(payment['paymentDate']);
      return isInSelectedPeriod(date);
    }).toList();

    double sales = 0;
    for (final bill in filteredBills) {
      sales += (bill['totalAmount'] as num).toDouble();
    }

    double received = 0;
    for (final payment in filteredPayments) {
      received += (payment['amount'] as num).toDouble();
    }

    if (!mounted) return;

    setState(() {
      totalSales = sales;
      totalPayments = received;
      totalBills = filteredBills.length;
    });
  }

  void changePeriod(ReportPeriod? period) {
    if (period == null) return;

    setState(() {
      selectedPeriod = period;
    });

    calculateReports();
  }

  Future<void> printReportPdf() async {
    if (isPrintingPdf) return;
    setState(() => isPrintingPdf = true);

    try {
      final fontData = await rootBundle.load(
        'assets/fonts/NotoNaskhArabic-Regular.ttf',
      );
      final font = pw.Font.ttf(fontData);
      final pdf = pw.Document();
      final bills = filteredBills;
      final payments = filteredPayments;
      final direction = urdu ? pw.TextDirection.rtl : pw.TextDirection.ltr;

      pw.Widget text(
        String value, {
        double size = 10,
        bool bold = false,
        pw.TextAlign align = pw.TextAlign.left,
      }) {
        return pw.Directionality(
          textDirection: direction,
          child: pw.Text(
            value,
            textAlign: align,
            style: pw.TextStyle(
              font: font,
              fontSize: size,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        );
      }

      pw.Widget cell(String value, {bool bold = false}) {
        return pw.Padding(
          padding: const pw.EdgeInsets.all(5),
          child: text(value, size: 8, bold: bold),
        );
      }

      final reportTitle = urdu
          ? 'آمدن اور وصولی کی رپورٹ'
          : 'SALES & RECEIPTS REPORT';
      final summaryRows = [
        [urdu ? 'کل بل / فروخت' : 'Sales (billed)', money(totalSales)],
        [urdu ? 'وصول شدہ رقم' : 'Payments received', money(totalPayments)],
        [
          urdu ? 'فروخت میں سے وصولی' : 'Sales less receipts',
          money(totalSales - totalPayments),
        ],
        [urdu ? 'بلوں کی تعداد' : 'Number of bills', totalBills.toString()],
      ];

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          theme: pw.ThemeData.withFont(base: font, bold: font),
          build: (_) => [
            pw.Center(child: text(reportTitle, size: 18, bold: true)),
            pw.SizedBox(height: 6),
            pw.Center(
              child: text(
                '${urdu ? 'مدت' : 'Period'}: ${periodName(selectedPeriod)}'
                '  •  ${urdu ? 'تاریخ' : 'Printed'}: ${formatDate(DateTime.now().toIso8601String())}',
              ),
            ),
            pw.SizedBox(height: 14),
            text(urdu ? 'خلاصہ' : 'SUMMARY', size: 13, bold: true),
            pw.SizedBox(height: 5),
            pw.Table(
              border: pw.TableBorder.all(color: PdfColors.grey500, width: 0.5),
              children: [
                for (final row in summaryRows)
                  pw.TableRow(
                    children: [cell(row[0], bold: true), cell(row[1])],
                  ),
              ],
            ),
            pw.SizedBox(height: 14),
            text(urdu ? 'فروخت / بل' : 'SALES / BILLS', size: 13, bold: true),
            pw.SizedBox(height: 5),
            if (bills.isEmpty)
              text(urdu ? 'کوئی بل موجود نہیں' : 'No bills in this period.')
            else
              pw.Table(
                border: pw.TableBorder.all(
                  color: PdfColors.grey500,
                  width: 0.5,
                ),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    children: [
                      cell(urdu ? 'تاریخ' : 'Date', bold: true),
                      cell(urdu ? 'کسٹمر' : 'Customer', bold: true),
                      cell(urdu ? 'بل نمبر' : 'Bill #', bold: true),
                      cell(urdu ? 'رقم' : 'Amount', bold: true),
                    ],
                  ),
                  ...bills.map(
                    (bill) => pw.TableRow(
                      children: [
                        cell(formatDate(bill['billDate'])),
                        cell(bill['customerName']?.toString() ?? '-'),
                        cell('#${bill['id']}'),
                        cell(money(bill['totalAmount'])),
                      ],
                    ),
                  ),
                ],
              ),
            pw.SizedBox(height: 14),
            text(
              urdu ? 'وصول شدہ ادائیگیاں' : 'PAYMENTS RECEIVED',
              size: 13,
              bold: true,
            ),
            pw.SizedBox(height: 5),
            if (payments.isEmpty)
              text(
                urdu
                    ? 'کوئی ادائیگی موجود نہیں'
                    : 'No payments in this period.',
              )
            else
              pw.Table(
                border: pw.TableBorder.all(
                  color: PdfColors.grey500,
                  width: 0.5,
                ),
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(
                      color: PdfColors.grey300,
                    ),
                    children: [
                      cell(urdu ? 'تاریخ' : 'Date', bold: true),
                      cell(urdu ? 'کسٹمر' : 'Customer', bold: true),
                      cell(urdu ? 'نوٹ' : 'Note', bold: true),
                      cell(urdu ? 'رقم' : 'Amount', bold: true),
                    ],
                  ),
                  ...payments.map(
                    (payment) => pw.TableRow(
                      children: [
                        cell(formatDate(payment['paymentDate'])),
                        cell(payment['customerName']?.toString() ?? '-'),
                        cell(payment['note']?.toString() ?? '-'),
                        cell(money(payment['amount'])),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
      );

      await Printing.layoutPdf(
        onLayout: (_) async => pdf.save(),
        name: 'vigi_khata_report_${selectedPeriod.name}.pdf',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${urdu ? 'PDF رپورٹ تیار نہیں ہو سکی' : 'Could not create PDF report'}: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => isPrintingPdf = false);
    }
  }

  String periodName(ReportPeriod period) {
    switch (period) {
      case ReportPeriod.today:
        return urdu ? 'آج' : 'Today';
      case ReportPeriod.last7Days:
        return urdu ? 'گزشتہ 7 دن' : 'Last 7 Days';
      case ReportPeriod.thisMonth:
        return urdu ? 'اس مہینے' : 'This Month';
      case ReportPeriod.allTime:
        return urdu ? 'تمام ریکارڈ' : 'All Time';
    }
  }

  String formatDate(dynamic value) {
    final date = parseDate(value);
    if (date == null) return '-';

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day/$month/$year';
  }

  String money(dynamic value) {
    final amount = value is num ? value.toDouble() : 0.0;
    return 'Rs. ${amount.toStringAsFixed(2)}';
  }

  List<Map<String, dynamic>> get filteredBills {
    final result = allBills.where((bill) {
      return isInSelectedPeriod(parseDate(bill['billDate']));
    }).toList();

    result.sort((a, b) {
      final dateA = parseDate(a['billDate']) ?? DateTime(2000);
      final dateB = parseDate(b['billDate']) ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });

    return result;
  }

  List<Map<String, dynamic>> get filteredPayments {
    final result = allPayments.where((payment) {
      return isInSelectedPeriod(parseDate(payment['paymentDate']));
    }).toList();

    result.sort((a, b) {
      final dateA = parseDate(a['paymentDate']) ?? DateTime(2000);
      final dateB = parseDate(b['paymentDate']) ?? DateTime(2000);
      return dateB.compareTo(dateA);
    });

    return result;
  }

  Widget summaryCard({
    required String title,
    required String amount,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      color: Colors.white,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              height: 48,
              width: 48,
              decoration: BoxDecoration(
                color: color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, color: color, size: 26),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    amount,
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF16834A)),
          const SizedBox(width: 8),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget buildBillsList() {
    final bills = filteredBills;

    if (bills.isEmpty) {
      return emptyMessage(
        urdu ? 'اس مدت میں کوئی بل موجود نہیں' : 'No bills in this period',
      );
    }

    return Column(
      children: bills.map((bill) {
        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE5F4EA),
              child: Icon(Icons.receipt_long, color: Color(0xFF16834A)),
            ),
            title: Text(
              bill['customerName']?.toString() ?? '-',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${urdu ? 'بل نمبر' : 'Bill'} #${bill['id']}  •  ${formatDate(bill['billDate'])}',
            ),
            trailing: Text(
              money(bill['totalAmount']),
              style: const TextStyle(
                color: Color(0xFF16834A),
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget buildPaymentsList() {
    final payments = filteredPayments;

    if (payments.isEmpty) {
      return emptyMessage(
        urdu
            ? 'اس مدت میں کوئی ادائیگی موجود نہیں'
            : 'No payments in this period',
      );
    }

    return Column(
      children: payments.map((payment) {
        final note = payment['note']?.toString() ?? '';

        return Card(
          color: Colors.white,
          elevation: 0,
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: const CircleAvatar(
              backgroundColor: Color(0xFFE8E5F8),
              child: Icon(Icons.payments, color: Colors.purple),
            ),
            title: Text(
              payment['customerName']?.toString() ?? '-',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              '${formatDate(payment['paymentDate'])}${note.isNotEmpty ? ' • $note' : ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: Text(
              money(payment['amount']),
              style: const TextStyle(
                color: Colors.purple,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget emptyMessage(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: Colors.grey),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(urdu ? 'رپورٹس' : 'Reports'),
          actions: [
            IconButton(
              onPressed: isLoading || errorMessage != null || isPrintingPdf
                  ? null
                  : printReportPdf,
              icon: isPrintingPdf
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.picture_as_pdf),
              tooltip: urdu ? 'رپورٹ PDF میں پرنٹ کریں' : 'Print report as PDF',
            ),
            IconButton(
              onPressed: isLoading ? null : loadReports,
              icon: const Icon(Icons.refresh),
              tooltip: urdu ? 'ریفریش' : 'Refresh',
            ),
          ],
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : errorMessage != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        size: 45,
                        color: Colors.red,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        urdu
                            ? 'رپورٹ لوڈ نہیں ہو سکی'
                            : 'Could not load reports',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 15),
                      FilledButton(
                        onPressed: loadReports,
                        child: Text(urdu ? 'دوبارہ کوشش' : 'Try Again'),
                      ),
                    ],
                  ),
                ),
              )
            : RefreshIndicator(
                onRefresh: loadReports,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                      urdu ? 'رپورٹ کی مدت منتخب کریں' : 'Select Report Period',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<ReportPeriod>(
                      value: selectedPeriod,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: ReportPeriod.values.map((period) {
                        return DropdownMenuItem(
                          value: period,
                          child: Text(periodName(period)),
                        );
                      }).toList(),
                      onChanged: changePeriod,
                    ),

                    const SizedBox(height: 15),

                    summaryCard(
                      title: urdu ? 'کل سیل' : 'Total Sales',
                      amount: money(totalSales),
                      icon: Icons.trending_up,
                      color: Colors.green,
                    ),

                    summaryCard(
                      title: urdu ? 'وصول شدہ رقم' : 'Payments Received',
                      amount: money(totalPayments),
                      icon: Icons.payments,
                      color: Colors.purple,
                    ),

                    summaryCard(
                      title: urdu ? 'بلوں کی تعداد' : 'Number of Bills',
                      amount: totalBills.toString(),
                      icon: Icons.receipt_long,
                      color: Colors.blue,
                    ),

                    sectionTitle(
                      urdu ? 'سیل کی تفصیل' : 'Sales Details',
                      Icons.receipt_long,
                    ),

                    buildBillsList(),

                    sectionTitle(
                      urdu ? 'وصول شدہ ادائیگیاں' : 'Received Payments',
                      Icons.account_balance_wallet,
                    ),

                    buildPaymentsList(),

                    const SizedBox(height: 25),
                  ],
                ),
              ),
      ),
    );
  }
}
