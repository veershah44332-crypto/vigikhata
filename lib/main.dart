
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'core/database/app_database.dart';
import 'screens/payments/receive_payment_screen.dart';
import 'screens/customers/customers_screen.dart';
import 'screens/products/products_screen.dart';
import 'screens/bills/new_bill_screen.dart';
import 'screens/ledger/customer_ledger_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SabziKhataApp());
}

const storage = FlutterSecureStorage();

class SabziKhataApp extends StatefulWidget {
  const SabziKhataApp({super.key});

  @override
  State<SabziKhataApp> createState() => _SabziKhataAppState();
}

class _SabziKhataAppState extends State<SabziKhataApp> {
  bool isUrdu = true;

  void changeLanguage(bool value) {
    setState(() {
      isUrdu = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sabzi Khata',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF16834A),
        scaffoldBackgroundColor: const Color(0xFFF5F8F5),
        fontFamily: 'Roboto',
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF16834A),
          foregroundColor: Colors.white,
        ),
      ),
      home: Directionality(
        textDirection: isUrdu ? TextDirection.rtl : TextDirection.ltr,
        child: LoginScreen(
          isUrdu: isUrdu,
          onLanguageChanged: changeLanguage,
        ),
      ),
    );
  }
}

// ---------------- LOGIN SCREEN ----------------

class LoginScreen extends StatefulWidget {
  final bool isUrdu;
  final ValueChanged<bool> onLanguageChanged;

  const LoginScreen({
    super.key,
    required this.isUrdu,
    required this.onLanguageChanged,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final pinController = TextEditingController();
  final confirmController = TextEditingController();

  bool isLoading = true;
  bool isSetup = false;
  bool isPinVisible = false;
  bool isSubmitting = false;

  @override
  void initState() {
    super.initState();
    checkExistingPin();
  }

  Future<void> checkExistingPin() async {
    try {
      final savedPin = await storage.read(key: 'sabzi_pin');

      if (!mounted) return;

      setState(() {
        isSetup = savedPin == null;
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage(
        widget.isUrdu
            ? 'PIN چیک کرنے میں مسئلہ ہوا'
            : 'Could not check saved PIN',
      );
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> submitPin() async {
    if (isSubmitting) return;

    final pin = pinController.text.trim();

    if (pin.length != 6) {
      showMessage(
        widget.isUrdu
            ? 'براہ کرم 6 ہندسوں کا PIN درج کریں'
            : 'Please enter a 6-digit PIN',
      );
      return;
    }

    if (isSetup && pin != confirmController.text.trim()) {
      showMessage(
        widget.isUrdu
            ? 'دونوں PIN ایک جیسے نہیں ہیں'
            : 'PINs do not match',
      );
      return;
    }

    setState(() {
      isSubmitting = true;
    });

    try {
      if (isSetup) {
        await storage.write(key: 'sabzi_pin', value: pin);
      } else {
        final savedPin = await storage.read(key: 'sabzi_pin');

        if (pin != savedPin) {
          showMessage(
            widget.isUrdu
                ? 'غلط PIN، دوبارہ کوشش کریں'
                : 'Incorrect PIN. Try again.',
          );
          return;
        }
      }

      if (!mounted) return;
      openDashboard();
    } catch (e) {
      showMessage(
        widget.isUrdu
            ? 'PIN محفوظ کرنے میں مسئلہ ہوا'
            : 'PIN operation failed',
      );
    } finally {
      if (mounted) {
        setState(() {
          isSubmitting = false;
        });
      }
    }
  }

  void openDashboard() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => DashboardScreen(
          isUrdu: widget.isUrdu,
          onLanguageChanged: widget.onLanguageChanged,
        ),
      ),
    );
  }

  @override
  void dispose() {
    pinController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final urdu = widget.isUrdu;

    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(
                          value: true,
                          label: Text('اردو'),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text('English'),
                        ),
                      ],
                      selected: {urdu},
                      onSelectionChanged: (value) {
                        widget.onLanguageChanged(value.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 35),
                  Container(
                    height: 105,
                    width: 105,
                    decoration: BoxDecoration(
                      color: const Color(0xFF16834A),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: const Icon(
                      Icons.shopping_basket_rounded,
                      color: Colors.white,
                      size: 58,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'سبزی کھاتہ',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                    ),
                  ),
                  const Text(
                    'SABZI KHATA',
                    style: TextStyle(
                      fontSize: 17,
                      letterSpacing: 3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    urdu
                        ? 'آپ کے کاروبار کا مکمل حساب'
                        : 'Manage your business accounts easily',
                    style: const TextStyle(
                      color: Colors.grey,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 40),
                  Card(
                    elevation: 1,
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Icon(
                            isSetup
                                ? Icons.lock_open_rounded
                                : Icons.lock_rounded,
                            size: 42,
                            color: Colors.green.shade700,
                          ),
                          const SizedBox(height: 15),
                          Text(
                            isSetup
                                ? (urdu ? 'نیا PIN بنائیں' : 'Create Your PIN')
                                : (urdu ? 'خوش آمدید' : 'Welcome Back'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isSetup
                                ? (urdu
                                    ? 'پہلی مرتبہ اپنا 6 ہندسوں کا خفیہ کوڈ بنائیں'
                                    : 'Create your 6-digit secret code')
                                : (urdu
                                    ? 'اپنا خفیہ کوڈ درج کریں'
                                    : 'Enter your secret PIN'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 25),
                          TextField(
                            controller: pinController,
                            keyboardType: TextInputType.number,
                            obscureText: !isPinVisible,
                            maxLength: 6,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              letterSpacing: 12,
                            ),
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: '● ● ● ● ● ●',
                              labelText: urdu ? 'خفیہ PIN' : 'Secret PIN',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              suffixIcon: IconButton(
                                onPressed: () {
                                  setState(() {
                                    isPinVisible = !isPinVisible;
                                  });
                                },
                                icon: Icon(
                                  isPinVisible
                                      ? Icons.visibility_off
                                      : Icons.visibility,
                                ),
                              ),
                            ),
                          ),
                          if (isSetup) ...[
                            const SizedBox(height: 15),
                            TextField(
                              controller: confirmController,
                              keyboardType: TextInputType.number,
                              obscureText: true,
                              maxLength: 6,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 22,
                                letterSpacing: 10,
                              ),
                              decoration: InputDecoration(
                                counterText: '',
                                hintText: '● ● ● ● ● ●',
                                labelText: urdu
                                    ? 'PIN دوبارہ درج کریں'
                                    : 'Confirm PIN',
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 54,
                            child: FilledButton.icon(
                              onPressed: isSubmitting ? null : submitPin,
                              icon: const Icon(Icons.arrow_forward),
                              label: Text(
                                isSubmitting
                                    ? (urdu ? 'انتظار کریں...' : 'Please wait...')
                                    : isSetup
                                        ? (urdu ? 'PIN محفوظ کریں' : 'Save PIN')
                                        : (urdu ? 'لاگ اِن کریں' : 'Login'),
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Text(
                    'OFFLINE • PRIVATE • SECURE',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 11,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------- DASHBOARD SCREEN ----------------

class DashboardScreen extends StatefulWidget {
  final bool isUrdu;
  final ValueChanged<bool> onLanguageChanged;

  const DashboardScreen({
    super.key,
    required this.isUrdu,
    required this.onLanguageChanged,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late bool urdu;

  double totalOutstanding = 0;
  bool isBalanceLoading = true;
  bool hasBalanceError = false;

  @override
  void initState() {
    super.initState();
    urdu = widget.isUrdu;
    loadTotalOutstanding();
  }

  // Database سے تمام گاہکوں کا بقایا حاصل کریں
  Future<void> loadTotalOutstanding() async {
    if (mounted) {
      setState(() {
        isBalanceLoading = true;
        hasBalanceError = false;
      });
    }

    try {
      final balances =
          await AppDatabase.instance.getCustomerBalances();

      double total = 0;

      for (final customer in balances) {
        total +=
            (customer['outstandingBalance'] as num).toDouble();
      }

      if (!mounted) return;

      setState(() {
        totalOutstanding = total;
        isBalanceLoading = false;
        hasBalanceError = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isBalanceLoading = false;
        hasBalanceError = true;
      });

      debugPrint('Dashboard balance error: $e');
    }
  }

  void changeLanguage(bool value) {
    setState(() {
      urdu = value;
    });

    widget.onLanguageChanged(value);
  }

  // Screen کھلنے کے بعد واپس آنے پر بقایا دوبارہ لوڈ ہوگا
  Future<void> openMenu(int index) async {
    if (index == 0) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CustomersScreen(isUrdu: urdu),
        ),
      );
    } else if (index == 1) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ProductsScreen(isUrdu: urdu),
        ),
      );
    } else if (index == 2) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NewBillScreen(isUrdu: urdu),
        ),
      );
    } else if (index == 3) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ReceivePaymentScreen(isUrdu: urdu),
        ),
      );
    } else if (index == 4) {
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => CustomerLedgerScreen(isUrdu: urdu),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            urdu
                ? 'یہ ماڈیول اگلے مرحلے میں بنائیں گے'
                : 'This module will be developed next',
          ),
        ),
      );
      return;
    }

    if (!mounted) return;

    // واپس Dashboard آنے پر بقایا تازہ کریں
    await loadTotalOutstanding();
  }

  @override
  Widget build(BuildContext context) {
    final menuItems = [
      (
        urdu ? 'گاہک' : 'Customers',
        Icons.people_alt_rounded,
        Colors.blue,
      ),
      (
        urdu ? 'سبزی اور ریٹ' : 'Products & Rates',
        Icons.inventory_2_rounded,
        Colors.orange,
      ),
      (
        urdu ? 'نیا بل' : 'New Bill',
        Icons.receipt_long_rounded,
        Colors.green,
      ),
      (
        urdu ? 'ادائیگی وصول' : 'Receive Payment',
        Icons.payments_rounded,
        Colors.purple,
      ),
      (
        urdu ? 'کسٹمر کھاتہ' : 'Customer Ledger',
        Icons.menu_book_rounded,
        Colors.teal,
      ),
      (
        urdu ? 'رپورٹس' : 'Reports',
        Icons.bar_chart_rounded,
        Colors.indigo,
      ),
      (
        urdu ? 'بیک اپ اور ریسٹور' : 'Backup & Restore',
        Icons.backup_rounded,
        Colors.brown,
      ),
      (
        urdu ? 'سیٹنگز' : 'Settings',
        Icons.settings_rounded,
        Colors.blueGrey,
      ),
    ];

    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(urdu ? 'سبزی کھاتہ' : 'Sabzi Khata'),
          actions: [
            PopupMenuButton<bool>(
              icon: const Icon(Icons.language),
              onSelected: changeLanguage,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: true,
                  child: Text('اردو'),
                ),
                PopupMenuItem(
                  value: false,
                  child: Text('English'),
                ),
              ],
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                urdu ? 'السلام علیکم!' : 'Welcome!',
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                urdu
                    ? 'آپ کے کاروبار کا آج کا حساب'
                    : 'Your business overview',
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),

              // TOTAL OUTSTANDING CARD
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [
                      Color(0xFF16834A),
                      Color(0xFF25A866),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            urdu ? 'کل بقایا رقم' : 'Total Outstanding',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: urdu ? 'ریفریش کریں' : 'Refresh',
                          onPressed: isBalanceLoading
                              ? null
                              : loadTotalOutstanding,
                          icon: const Icon(
                            Icons.refresh_rounded,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    if (isBalanceLoading)
                      const SizedBox(
                        height: 38,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(
                            height: 25,
                            width: 25,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 3,
                            ),
                          ),
                        ),
                      )
                    else if (hasBalanceError)
                      Text(
                        urdu
                            ? 'رقم حاصل نہیں ہو سکی'
                            : 'Could not load balance',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      )
                    else
                      Text(
                        'Rs. ${totalOutstanding.toStringAsFixed(2)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                    const SizedBox(height: 8),
                    Text(
                      urdu
                          ? 'تمام گاہکوں کا بقایا کھاتہ'
                          : 'All customer balances',
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),
              Text(
                urdu ? 'مین مینیو' : 'Main Menu',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 15),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: menuItems.length,
                gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.3,
                ),
                itemBuilder: (context, index) {
                  final item = menuItems[index];

                  return Card(
                    color: Colors.white,
                    elevation: 1,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => openMenu(index),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            item.$2,
                            size: 35,
                            color: item.$3,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            item.$1,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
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
      ),
    );
  }
}
