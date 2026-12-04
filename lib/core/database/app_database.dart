import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _database;
  static const int _databaseVersion = 4;

  Future<String> get _databaseFilePath async {
    final dbPath = await getDatabasesPath();
    return join(dbPath, 'sabzi_khata.db');
  }

  Future<Database> get database async {
    if (_database != null) return _database!;

    final pathName = await _databaseFilePath;

    _database = await openDatabase(
      pathName,
      version: _databaseVersion,
      onCreate: (db, version) async {
        await _createProductsTable(db);
        await _createCustomersTable(db);
        await _createBillsTables(db);
        await _createPaymentsTable(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createCustomersTable(db);
        }
        if (oldVersion < 3) {
          await _createBillsTables(db);
        }
        if (oldVersion < 4) {
          await _createPaymentsTable(db);
        }
      },
    );

    return _database!;
  }

  // PRODUCTS TABLE

  Future<void> _createProductsTable(Database db) async {
    await db.execute('''
      CREATE TABLE products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        nameUrdu TEXT NOT NULL,
        nameEnglish TEXT NOT NULL,
        rate REAL NOT NULL,
        isRegular INTEGER NOT NULL DEFAULT 0,
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL
      )
    ''');
  }

  // CUSTOMERS TABLE

  Future<void> _createCustomersTable(Database db) async {
    await db.execute('''
      CREATE TABLE customers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        openingBalance REAL NOT NULL DEFAULT 0,
        notes TEXT,
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL
      )
    ''');
  }

  // BILLS TABLES

  Future<void> _createBillsTables(Database db) async {
    await db.execute('''
      CREATE TABLE bills (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customerId INTEGER NOT NULL,
        customerName TEXT NOT NULL,
        totalAmount REAL NOT NULL,
        billDate TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE bill_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        billId INTEGER NOT NULL,
        productId INTEGER,
        productNameUrdu TEXT NOT NULL,
        productNameEnglish TEXT NOT NULL,
        ratePerKg REAL NOT NULL,
        weightGrams INTEGER NOT NULL,
        amount REAL NOT NULL
      )
    ''');
  }

  // PAYMENTS TABLE

  Future<void> _createPaymentsTable(Database db) async {
    await db.execute('''
      CREATE TABLE payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        customerId INTEGER NOT NULL,
        customerName TEXT NOT NULL,
        amount REAL NOT NULL,
        paymentDate TEXT NOT NULL,
        note TEXT
      )
    ''');
  }

  // PRODUCT METHODS

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await database;
    return db.query(
      'products',
      where: 'isActive = ?',
      whereArgs: [1],
      orderBy: 'nameEnglish ASC',
    );
  }

  Future<List<Map<String, dynamic>>> getRegularProducts() async {
    final db = await database;
    return db.query(
      'products',
      where: 'isActive = ? AND isRegular = ?',
      whereArgs: [1, 1],
      orderBy: 'nameEnglish ASC',
    );
  }

  Future<int> addProduct({
    required String nameUrdu,
    required String nameEnglish,
    required double rate,
    required bool isRegular,
  }) async {
    final db = await database;
    return db.insert('products', {
      'nameUrdu': nameUrdu,
      'nameEnglish': nameEnglish,
      'rate': rate,
      'isRegular': isRegular ? 1 : 0,
      'isActive': 1,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateProduct({
    required int id,
    required String nameUrdu,
    required String nameEnglish,
    required double rate,
    required bool isRegular,
  }) async {
    final db = await database;
    return db.update(
      'products',
      {
        'nameUrdu': nameUrdu,
        'nameEnglish': nameEnglish,
        'rate': rate,
        'isRegular': isRegular ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deactivateProduct(int id) async {
    final db = await database;
    return db.update(
      'products',
      {'isActive': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // CUSTOMER METHODS

  Future<List<Map<String, dynamic>>> getCustomers() async {
    final db = await database;
    return db.query(
      'customers',
      where: 'isActive = ?',
      whereArgs: [1],
      orderBy: 'name ASC',
    );
  }

  Future<int> addCustomer({
    required String name,
    String? phone,
    String? address,
    double openingBalance = 0,
    String? notes,
  }) async {
    final db = await database;
    return db.insert('customers', {
      'name': name,
      'phone': phone,
      'address': address,
      'openingBalance': openingBalance,
      'notes': notes,
      'isActive': 1,
      'createdAt': DateTime.now().toIso8601String(),
    });
  }

  Future<int> updateCustomer({
    required int id,
    required String name,
    String? phone,
    String? address,
    required double openingBalance,
    String? notes,
  }) async {
    final db = await database;
    return db.update(
      'customers',
      {
        'name': name,
        'phone': phone,
        'address': address,
        'openingBalance': openingBalance,
        'notes': notes,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deactivateCustomer(int id) async {
    final db = await database;
    return db.update(
      'customers',
      {'isActive': 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteSettledCustomerLedger(int customerId) async {
    final db = await database;

    await db.transaction((txn) async {
      final result = await txn.rawQuery(
        '''
        SELECT
          c.openingBalance
          + COALESCE((
            SELECT SUM(b.totalAmount)
            FROM bills b
            WHERE b.customerId = c.id
          ), 0)
          - COALESCE((
            SELECT SUM(p.amount)
            FROM payments p
            WHERE p.customerId = c.id
          ), 0) AS balance
        FROM customers c
        WHERE c.id = ?
      ''',
        [customerId],
      );

      if (result.isEmpty) {
        throw StateError('Customer not found.');
      }

      final balance = (result.first['balance'] as num).toDouble();
      if (balance > 0.000001) {
        throw StateError('Customer ledger has an outstanding balance.');
      }

      await txn.delete(
        'bill_items',
        where: 'billId IN (SELECT id FROM bills WHERE customerId = ?)',
        whereArgs: [customerId],
      );
      await txn.delete(
        'bills',
        where: 'customerId = ?',
        whereArgs: [customerId],
      );
      await txn.delete(
        'payments',
        where: 'customerId = ?',
        whereArgs: [customerId],
      );
      await txn.delete('customers', where: 'id = ?', whereArgs: [customerId]);
    });
  }

  Future<Uint8List> exportDatabase() async {
    final db = await database;
    await db.rawQuery('PRAGMA wal_checkpoint(FULL)');
    await db.close();
    _database = null;

    final pathName = await _databaseFilePath;
    return File(pathName).readAsBytes();
  }

  Future<void> restoreDatabase(Uint8List bytes) async {
    final pathName = await _databaseFilePath;
    final temporaryPath = '$pathName.restore-new';
    final previousPath = '$pathName.restore-old';
    final temporaryFile = File(temporaryPath);
    final databaseFile = File(pathName);
    final previousFile = File(previousPath);

    await temporaryFile.writeAsBytes(bytes, flush: true);

    Database? validationDb;
    try {
      validationDb = await openDatabase(
        temporaryPath,
        readOnly: true,
        singleInstance: false,
      );
      final integrity = await validationDb.rawQuery('PRAGMA integrity_check');
      final integrityResult = integrity.first.values.first.toString();
      final tables = await validationDb.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      final tableNames = tables.map((row) => row['name'].toString()).toSet();
      final versionResult = await validationDb.rawQuery('PRAGMA user_version');
      final version = (versionResult.first.values.first as num).toInt();
      const requiredColumns = {
        'products': {
          'id',
          'nameUrdu',
          'nameEnglish',
          'rate',
          'isRegular',
          'isActive',
          'createdAt',
        },
        'customers': {
          'id',
          'name',
          'phone',
          'address',
          'openingBalance',
          'notes',
          'isActive',
          'createdAt',
        },
        'bills': {
          'id',
          'customerId',
          'customerName',
          'totalAmount',
          'billDate',
          'createdAt',
        },
        'bill_items': {
          'id',
          'billId',
          'productId',
          'productNameUrdu',
          'productNameEnglish',
          'ratePerKg',
          'weightGrams',
          'amount',
        },
        'payments': {
          'id',
          'customerId',
          'customerName',
          'amount',
          'paymentDate',
          'note',
        },
      };
      var hasExpectedSchema = true;
      for (final entry in requiredColumns.entries) {
        if (!tableNames.contains(entry.key)) {
          hasExpectedSchema = false;
          break;
        }
        final columns = await validationDb.rawQuery(
          'PRAGMA table_info(${entry.key})',
        );
        final columnNames = columns
            .map((column) => column['name'].toString())
            .toSet();
        if (!columnNames.containsAll(entry.value)) {
          hasExpectedSchema = false;
          break;
        }
      }

      if (integrityResult != 'ok' ||
          !hasExpectedSchema ||
          version != _databaseVersion) {
        throw FormatException('The selected file is not a valid app backup.');
      }
    } catch (_) {
      if (await temporaryFile.exists()) await temporaryFile.delete();
      rethrow;
    } finally {
      await validationDb?.close();
    }

    final existingDatabase = _database;
    if (existingDatabase != null) {
      await existingDatabase.close();
      _database = null;
    }

    final walFile = File('$pathName-wal');
    final shmFile = File('$pathName-shm');
    if (await walFile.exists()) await walFile.delete();
    if (await shmFile.exists()) await shmFile.delete();
    if (await previousFile.exists()) await previousFile.delete();

    var movedCurrentDatabase = false;
    try {
      if (await databaseFile.exists()) {
        await databaseFile.rename(previousPath);
        movedCurrentDatabase = true;
      }
      await temporaryFile.rename(pathName);
      if (movedCurrentDatabase && await previousFile.exists()) {
        await previousFile.delete();
      }
    } catch (_) {
      if (movedCurrentDatabase &&
          !await databaseFile.exists() &&
          await previousFile.exists()) {
        await previousFile.rename(pathName);
      }
      rethrow;
    } finally {
      if (await temporaryFile.exists()) await temporaryFile.delete();
    }

    await database;
  }

  // SAVE BILL

  Future<int> saveBill({
    required int customerId,
    required String customerName,
    required double totalAmount,
    required List<Map<String, dynamic>> items,
  }) async {
    final db = await database;

    return db.transaction((txn) async {
      final now = DateTime.now().toIso8601String();

      final billId = await txn.insert('bills', {
        'customerId': customerId,
        'customerName': customerName,
        'totalAmount': totalAmount,
        'billDate': now,
        'createdAt': now,
      });

      for (final item in items) {
        await txn.insert('bill_items', {
          'billId': billId,
          'productId': item['productId'],
          'productNameUrdu': item['productNameUrdu'],
          'productNameEnglish': item['productNameEnglish'],
          'ratePerKg': item['ratePerKg'],
          'weightGrams': item['weightGrams'],
          'amount': item['amount'],
        });
      }

      return billId;
    });
  }

  // GET BILLS

  Future<List<Map<String, dynamic>>> getBills() async {
    final db = await database;
    return db.query('bills', orderBy: 'id DESC');
  }

  Future<List<Map<String, dynamic>>> getPayments() async {
    final db = await database;
    return db.query('payments', orderBy: 'id DESC');
  }

  Future<List<Map<String, dynamic>>> getBillItems(int billId) async {
    final db = await database;
    return db.query('bill_items', where: 'billId = ?', whereArgs: [billId]);
  }

  // SAVE CUSTOMER PAYMENT

  Future<int> savePayment({
    required int customerId,
    required String customerName,
    required double amount,
    String? note,
  }) async {
    if (amount <= 0) {
      throw ArgumentError('Payment amount must be greater than zero.');
    }

    final db = await database;
    return db.insert('payments', {
      'customerId': customerId,
      'customerName': customerName,
      'amount': amount,
      'paymentDate': DateTime.now().toIso8601String(),
      'note': note,
    });
  }

  // GET ONE CUSTOMER OUTSTANDING BALANCE

  Future<double> getCustomerOutstanding(int customerId) async {
    final db = await database;

    final result = await db.rawQuery(
      '''
      SELECT
        c.openingBalance
        + COALESCE((
          SELECT SUM(b.totalAmount)
          FROM bills b
          WHERE b.customerId = c.id
        ), 0)
        - COALESCE((
          SELECT SUM(p.amount)
          FROM payments p
          WHERE p.customerId = c.id
        ), 0) AS balance
      FROM customers c
      WHERE c.id = ?
    ''',
      [customerId],
    );

    if (result.isEmpty) return 0;

    return (result.first['balance'] as num).toDouble();
  }

  // GET ALL CUSTOMERS WITH OUTSTANDING BALANCES

  Future<List<Map<String, dynamic>>> getCustomerBalances() async {
    final db = await database;

    return db.rawQuery('''
      SELECT
        c.id,
        c.name,
        c.phone,
        c.openingBalance,
        c.openingBalance
        + COALESCE((
          SELECT SUM(b.totalAmount)
          FROM bills b
          WHERE b.customerId = c.id
        ), 0)
        - COALESCE((
          SELECT SUM(p.amount)
          FROM payments p
          WHERE p.customerId = c.id
        ), 0) AS outstandingBalance
      FROM customers c
      WHERE c.isActive = 1
      ORDER BY c.name ASC
    ''');
  }

  // GET CUSTOMER PAYMENT HISTORY

  Future<List<Map<String, dynamic>>> getCustomerPayments(int customerId) async {
    final db = await database;

    return db.query(
      'payments',
      where: 'customerId = ?',
      whereArgs: [customerId],
      orderBy: 'id DESC',
    );
  }
}
