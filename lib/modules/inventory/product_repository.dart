import 'package:sqflite/sqflite.dart';

typedef ProductDatabaseProvider = Future<Database> Function();

class ProductRecord {
  const ProductRecord({
    this.id,
    this.code = '',
    this.barcode = '',
    required this.name,
    this.unit = 'حبة',
    this.currencyCode = 'SAR',
    this.purchasePrice = 0,
    this.salePrice = 0,
    this.unit2 = '',
    this.unit2Factor = 0,
    this.unit2SalePrice = 0,
    this.unit3 = '',
    this.unit3Factor = 0,
    this.unit3SalePrice = 0,
    this.defaultUnit = 1,
    this.openingQuantity = 0,
    this.expiryEnabled = false,
    this.expiryDate = '',
    this.defaultCashboxId,
    this.defaultStoreId,
    this.isActive = true,
    this.currentStock = 0,
    this.createdAt = '',
    this.updatedAt = '',
  });

  final int? id;
  final String code;
  final String barcode;
  final String name;
  final String unit;
  final String currencyCode;
  final double purchasePrice;
  final double salePrice;
  final String unit2;
  final double unit2Factor;
  final double unit2SalePrice;
  final String unit3;
  final double unit3Factor;
  final double unit3SalePrice;
  final int defaultUnit;
  final double openingQuantity;
  final bool expiryEnabled;
  final String expiryDate;
  final int? defaultCashboxId;
  final int? defaultStoreId;
  final bool isActive;
  final double currentStock;
  final String createdAt;
  final String updatedAt;

  factory ProductRecord.fromMap(Map<String, Object?> map) {
    double number(String key) => (map[key] as num?)?.toDouble() ?? 0;

    return ProductRecord(
      id: map['id'] as int?,
      code: map['code'] as String? ?? '',
      barcode: map['barcode'] as String? ?? '',
      name: map['name'] as String? ?? '',
      unit: map['unit'] as String? ?? 'حبة',
      currencyCode: map['currency_code'] as String? ?? 'SAR',
      purchasePrice: number('purchase_price'),
      salePrice: number('sale_price'),
      unit2: map['unit2'] as String? ?? '',
      unit2Factor: number('unit2_factor'),
      unit2SalePrice: number('unit2_sale_price'),
      unit3: map['unit3'] as String? ?? '',
      unit3Factor: number('unit3_factor'),
      unit3SalePrice: number('unit3_sale_price'),
      defaultUnit: map['default_unit'] as int? ?? 1,
      openingQuantity: number('opening_quantity'),
      expiryEnabled: (map['expiry_enabled'] as int? ?? 0) == 1,
      expiryDate: map['expiry_date'] as String? ?? '',
      defaultCashboxId: map['default_cashbox_id'] as int?,
      defaultStoreId: map['default_store_id'] as int?,
      isActive: (map['is_active'] as int? ?? 1) == 1,
      currentStock: number('current_stock'),
      createdAt: map['created_at'] as String? ?? '',
      updatedAt: map['updated_at'] as String? ?? '',
    );
  }

  Map<String, Object?> toMap({required String timestamp}) => {
        'code': code.trim(),
        'barcode': barcode.trim(),
        'name': name.trim(),
        'unit': unit.trim(),
        'currency_code': currencyCode,
        'purchase_price': purchasePrice,
        'sale_price': salePrice,
        'unit2': unit2.trim(),
        'unit2_factor': unit2Factor,
        'unit2_sale_price': unit2SalePrice,
        'unit3': unit3.trim(),
        'unit3_factor': unit3Factor,
        'unit3_sale_price': unit3SalePrice,
        'default_unit': defaultUnit,
        'opening_quantity': openingQuantity,
        'expiry_enabled': expiryEnabled ? 1 : 0,
        'expiry_date': expiryEnabled ? expiryDate : '',
        'default_cashbox_id': defaultCashboxId,
        'default_store_id': defaultStoreId,
        'is_active': isActive ? 1 : 0,
        'updated_at': timestamp,
      };
}

class ProductLookupOption {
  const ProductLookupOption({required this.id, required this.name});

  final int id;
  final String name;
}

class ProductFormOptions {
  const ProductFormOptions({
    required this.stores,
    required this.cashboxes,
    required this.defaultStoreId,
    required this.defaultCurrencyCode,
  });

  final List<ProductLookupOption> stores;
  final List<ProductLookupOption> cashboxes;
  final int? defaultStoreId;
  final String defaultCurrencyCode;
}

class ProductRepository {
  ProductRepository(this.databaseProvider);

  final ProductDatabaseProvider databaseProvider;

  Future<List<ProductRecord>> getProducts({
    String search = '',
    bool? activeOnly,
  }) async {
    final db = await databaseProvider();
    final conditions = <String>[];
    final arguments = <Object?>[];
    final value = search.trim();

    if (value.isNotEmpty) {
      conditions.add(
        '(p.name LIKE ? OR p.code LIKE ? OR p.barcode LIKE ?)',
      );
      final pattern = '%$value%';
      arguments.addAll([pattern, pattern, pattern]);
    }
    if (activeOnly != null) {
      conditions.add('p.is_active = ?');
      arguments.add(activeOnly ? 1 : 0);
    }

    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';
    final rows = await db.rawQuery('''
      SELECT p.*, COALESCE(SUM(ps.quantity), p.opening_quantity, 0) AS current_stock
      FROM products p
      LEFT JOIN product_stocks ps ON ps.product_id = p.id
      $where
      GROUP BY p.id
      ORDER BY p.name COLLATE NOCASE ASC, p.id DESC
    ''', arguments);

    return rows.map(ProductRecord.fromMap).toList();
  }

  Future<ProductFormOptions> getFormOptions() async {
    final db = await databaseProvider();

    final storeRows = await db.query(
      'stores',
      columns: ['id', 'name', 'is_default'],
      where: 'is_active = 1',
      orderBy: 'is_default DESC, name COLLATE NOCASE ASC',
    );
    final stores = storeRows
        .map(
          (row) => ProductLookupOption(
            id: row['id'] as int,
            name: row['name'] as String,
          ),
        )
        .toList();

    int? defaultStoreId;
    for (final row in storeRows) {
      if ((row['is_default'] as int? ?? 0) == 1) {
        defaultStoreId = row['id'] as int;
        break;
      }
    }
    defaultStoreId ??= stores.isEmpty ? null : stores.first.id;

    final roots = await db.query(
      'accounts',
      columns: ['id'],
      where: 'code = ?',
      whereArgs: ['4000'],
      limit: 1,
    );

    var cashboxRows = <Map<String, Object?>>[];
    if (roots.isNotEmpty) {
      cashboxRows = await db.query(
        'accounts',
        columns: ['id', 'name'],
        where: 'parent_id = ? AND is_active = 1',
        whereArgs: [roots.first['id']],
        orderBy: 'code COLLATE NOCASE ASC',
      );
    }
    final cashboxes = cashboxRows
        .map(
          (row) => ProductLookupOption(
            id: row['id'] as int,
            name: row['name'] as String,
          ),
        )
        .toList();

    final settings = await db.query(
      'invoice_settings',
      columns: ['default_currency_code'],
      where: 'id = 1',
      limit: 1,
    );
    final currency = settings.isEmpty
        ? 'SAR'
        : (settings.first['default_currency_code'] as String? ?? 'SAR');

    return ProductFormOptions(
      stores: stores,
      cashboxes: cashboxes,
      defaultStoreId: defaultStoreId,
      defaultCurrencyCode: currency,
    );
  }

  Future<int> save(ProductRecord product) async {
    final db = await databaseProvider();
    final now = DateTime.now().toIso8601String();
    final values = product.toMap(timestamp: now);

    return db.transaction((txn) async {
      if (product.id == null) {
        values['created_at'] = now;
        final id = await txn.insert('products', values);
        if (product.defaultStoreId != null) {
          await txn.insert(
            'product_stocks',
            {
              'product_id': id,
              'store_id': product.defaultStoreId,
              'quantity': product.openingQuantity,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
        return id;
      }

      await txn.update(
        'products',
        values,
        where: 'id = ?',
        whereArgs: [product.id],
      );
      return product.id!;
    });
  }

  Future<void> setActive(int productId, bool isActive) async {
    final db = await databaseProvider();
    await db.update(
      'products',
      {
        'is_active': isActive ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [productId],
    );
  }
}
