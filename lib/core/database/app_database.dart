
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _database;

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    final dbPath = await getDatabasesPath();
    final pathName = join(dbPath, 'sabzi_khata.db');

    _database = await openDatabase(
      pathName,
      version: 2,

      // First time database creation
      onCreate: (db, version) async {
        await _createProductsTable(db);
        await _createCustomersTable(db);
      },

      // Existing database upgrade
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createCustomersTable(db);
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

  // =========================
  // PRODUCT METHODS
  // =========================

  Future<List<Map<String, dynamic>>> getProducts() async {
    final db = await database;

    return db.query(
      'products',
      where: 'isActive = ?',
      whereArgs: [1],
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

  // =========================
  // CUSTOMER METHODS
  // =========================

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
}
