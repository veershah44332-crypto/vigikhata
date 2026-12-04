import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/database/app_database.dart';

class SettingsScreen extends StatefulWidget {
  final bool isUrdu;
  final bool backupOnly;

  const SettingsScreen({
    super.key,
    required this.isUrdu,
    this.backupOnly = false,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final shopNameController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();

  bool isLoading = true;
  bool isSaving = false;
  bool isBackingUp = false;

  String currency = 'PKR';

  bool get urdu => widget.isUrdu;

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  Future<void> loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      shopNameController.text = prefs.getString('shop_name') ?? 'سبزی کھاتہ';

      phoneController.text = prefs.getString('shop_phone') ?? '';

      addressController.text = prefs.getString('shop_address') ?? '';

      currency = prefs.getString('shop_currency') ?? 'PKR';
    } catch (e) {
      showMessage(urdu ? 'سیٹنگز لوڈ نہیں ہو سکیں' : 'Could not load settings');
    }

    if (!mounted) return;

    setState(() {
      isLoading = false;
    });
  }

  Future<void> saveSettings() async {
    if (isSaving) return;

    setState(() {
      isSaving = true;
    });

    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setString('shop_name', shopNameController.text.trim());

      await prefs.setString('shop_phone', phoneController.text.trim());

      await prefs.setString('shop_address', addressController.text.trim());

      await prefs.setString('shop_currency', currency);

      if (!mounted) return;

      showMessage(
        urdu ? 'سیٹنگز محفوظ ہو گئیں' : 'Settings saved successfully',
      );
    } catch (e) {
      if (!mounted) return;

      showMessage(
        urdu ? 'سیٹنگز محفوظ نہیں ہو سکیں' : 'Could not save settings',
      );
    } finally {
      if (mounted) {
        setState(() {
          isSaving = false;
        });
      }
    }
  }

  Future<void> createBackup() async {
    if (isBackingUp) return;
    setState(() => isBackingUp = true);

    try {
      final databaseBytes = await AppDatabase.instance.exportDatabase();
      final prefs = await SharedPreferences.getInstance();
      final preferences = <String, Object?>{
        for (final key in prefs.getKeys()) key: prefs.get(key),
      };
      final backup = jsonEncode({
        'format': 'vigi_khata_backup',
        'version': 1,
        'database': base64Encode(databaseBytes),
        'preferences': preferences,
      });

      final savedPath = await FilePicker.saveFile(
        dialogTitle: urdu ? 'بیک اپ محفوظ کریں' : 'Save app backup',
        fileName: 'vigi_khata_backup.json',
        mimeType: 'application/json',
        bytes: Uint8List.fromList(utf8.encode(backup)),
      );

      if (savedPath != null && mounted) {
        showMessage(urdu ? 'بیک اپ فائل محفوظ ہو گئی' : 'Backup file saved');
      }
    } catch (e) {
      if (mounted) {
        showMessage(
          '${urdu ? 'بیک اپ نہیں بن سکا' : 'Could not create backup'}: $e',
        );
      }
    } finally {
      if (mounted) setState(() => isBackingUp = false);
    }
  }

  Future<void> restoreBackup() async {
    if (isBackingUp) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(urdu ? 'بیک اپ بحال کریں؟' : 'Restore this backup?'),
        content: Text(
          urdu
              ? 'موجودہ گاہک، بل، ادائیگیاں اور دکان کی سیٹنگز منتخب بیک اپ سے تبدیل ہو جائیں گی۔ پہلے موجودہ ڈیٹا کا بیک اپ بنا لیں۔'
              : 'This replaces current customers, bills, payments, and shop settings with the selected backup. Create a backup of current data first if needed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(urdu ? 'منسوخ' : 'Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(urdu ? 'آگے بڑھیں' : 'Continue'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => isBackingUp = true);
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: urdu ? 'بیک اپ فائل منتخب کریں' : 'Select backup file',
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (file == null) return;

      final backupBytes = await file.readAsBytes();
      final decoded = jsonDecode(utf8.decode(backupBytes));
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != 'vigi_khata_backup' ||
          decoded['version'] != 1 ||
          decoded['database'] is! String ||
          decoded['preferences'] is! Map) {
        throw const FormatException(
          'This is not a supported Vigi Khata backup.',
        );
      }

      final preferences = Map<String, dynamic>.from(
        decoded['preferences'] as Map,
      );
      for (final value in preferences.values) {
        if (value != null &&
            value is! String &&
            value is! int &&
            value is! double &&
            value is! bool &&
            (value is! List || value.any((item) => item is! String))) {
          throw const FormatException('Backup contains unsupported settings.');
        }
      }

      final databaseBytes = base64Decode(decoded['database'] as String);
      await AppDatabase.instance.restoreDatabase(databaseBytes);

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      for (final entry in preferences.entries) {
        final value = entry.value;
        if (value is String) {
          await prefs.setString(entry.key, value);
        } else if (value is int) {
          await prefs.setInt(entry.key, value);
        } else if (value is double) {
          await prefs.setDouble(entry.key, value);
        } else if (value is bool) {
          await prefs.setBool(entry.key, value);
        } else if (value is List) {
          await prefs.setStringList(entry.key, value.cast<String>());
        }
      }

      await loadSettings();
      if (mounted) {
        showMessage(
          urdu
              ? 'بیک اپ بحال ہو گیا۔ آپ کا PIN اس ڈیوائس پر برقرار ہے۔'
              : 'Backup restored. Your PIN remains on this device.',
        );
      }
    } catch (e) {
      if (mounted) {
        showMessage(
          '${urdu ? 'بیک اپ بحال نہیں ہو سکا' : 'Could not restore backup'}: $e',
        );
      }
    } finally {
      if (mounted) setState(() => isBackingUp = false);
    }
  }

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Widget buildTextField({
    required String label,
    required String hint,
    required TextEditingController controller,
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon == null ? null : Icon(icon),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    );
  }

  @override
  void dispose() {
    shopNameController.dispose();
    phoneController.dispose();
    addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: urdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.backupOnly
                ? (urdu ? 'بیک اپ اور بحالی' : 'Backup & Restore')
                : (urdu ? 'سیٹنگز' : 'Settings'),
          ),
        ),
        body: isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.backupOnly) ...[
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: const Color(0xFF16834A),
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.store_rounded,
                              size: 48,
                              color: Colors.white,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              urdu ? 'دکان کی معلومات' : 'Shop Information',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 21,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              urdu
                                  ? 'اپنے کاروبار کی تفصیلات درج کریں'
                                  : 'Enter your business details',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      buildTextField(
                        label: urdu ? 'دکان کا نام' : 'Shop Name',
                        hint: urdu ? 'دکان کا نام لکھیں' : 'Enter shop name',
                        controller: shopNameController,
                        icon: Icons.store,
                      ),

                      buildTextField(
                        label: urdu ? 'موبائل نمبر' : 'Phone Number',
                        hint: '03XXXXXXXXX',
                        controller: phoneController,
                        icon: Icons.phone,
                        keyboardType: TextInputType.phone,
                      ),

                      buildTextField(
                        label: urdu ? 'دکان کا پتہ' : 'Shop Address',
                        hint: urdu ? 'مکمل پتہ لکھیں' : 'Enter shop address',
                        controller: addressController,
                        icon: Icons.location_on,
                        maxLines: 3,
                      ),

                      const SizedBox(height: 5),

                      Text(
                        urdu ? 'کرنسی' : 'Currency',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),

                      const SizedBox(height: 8),

                      DropdownButtonFormField<String>(
                        value: currency,
                        decoration: InputDecoration(
                          filled: true,
                          fillColor: Colors.white,
                          prefixIcon: const Icon(Icons.currency_exchange),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'PKR',
                            child: Text('PKR - Pakistani Rupee'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value == null) return;

                          setState(() {
                            currency = value;
                          });
                        },
                      ),

                      const SizedBox(height: 28),

                      SizedBox(
                        height: 54,
                        child: FilledButton.icon(
                          onPressed: isSaving ? null : saveSettings,
                          icon: const Icon(Icons.save_rounded),
                          label: Text(
                            isSaving
                                ? (urdu ? 'محفوظ ہو رہا ہے...' : 'Saving...')
                                : (urdu
                                      ? 'سیٹنگز محفوظ کریں'
                                      : 'Save Settings'),
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),

                      const SizedBox(height: 15),

                      Center(
                        child: Text(
                          urdu ? 'یہ معلومات آپ کے موبائل میں محفوظ رہیں گی' : 'These settings are saved locally on your phone',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            urdu
                                ? 'ڈیٹا بیک اپ اور بحالی'
                                : 'Data Backup & Restore',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            urdu
                                ? 'بیک اپ میں گاہک، مصنوعات، بل، ادائیگیاں اور دکان کی سیٹنگز شامل ہیں۔ PIN اسی ڈیوائس پر محفوظ رہے گا۔'
                                : 'Backup includes customers, products, bills, payments, and shop settings. Your PIN stays on this device.',
                            style: const TextStyle(color: Colors.grey),
                          ),
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            onPressed: isBackingUp ? null : createBackup,
                            icon: const Icon(Icons.download),
                            label: Text(
                              isBackingUp
                                  ? (urdu
                                        ? 'براہ کرم انتظار کریں...'
                                        : 'Please wait...')
                                  : (urdu
                                        ? 'بیک اپ فائل بنائیں'
                                        : 'Create backup file'),
                            ),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: isBackingUp ? null : restoreBackup,
                            icon: const Icon(Icons.settings_backup_restore),
                            label: Text(
                              urdu ? 'بیک اپ بحال کریں' : 'Restore from backup',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
