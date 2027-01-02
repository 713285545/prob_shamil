import 'package:sqflite/sqflite.dart';

class InvoiceDatabase {
  InvoiceDatabase._();

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS stores (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL UNIQUE,
        name TEXT NOT NULL,
        is_default INTEGER NOT NULL DEFAULT 0,
        is_active INTEGER NOT NULL DEFAULT 1
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS products (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        code TEXT NOT NULL DEFAULT '',
        barcode TEXT NOT NULL DEFAULT '',
        currency_code TEXT NOT NULL DEFAULT 'SAR',
        name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'حبة',
        purchase_price REAL NOT NULL DEFAULT 0,
        sale_price REAL NOT NULL DEFAULT 0,
        unit2 TEXT NOT NULL DEFAULT '',
        unit2_factor REAL NOT NULL DEFAULT 0,
        unit2_sale_price REAL NOT NULL DEFAULT 0,
        unit3 TEXT NOT NULL DEFAULT '',
        unit3_factor REAL NOT NULL DEFAULT 0,
        unit3_sale_price REAL NOT NULL DEFAULT 0,
        default_unit INTEGER NOT NULL DEFAULT 1,
        opening_quantity REAL NOT NULL DEFAULT 0,
        expiry_enabled INTEGER NOT NULL DEFAULT 0,
        expiry_date TEXT NOT NULL DEFAULT '',
        default_cashbox_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
        default_store_id INTEGER REFERENCES stores(id) ON DELETE SET NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_stocks (
        product_id INTEGER NOT NULL,
        store_id INTEGER NOT NULL,
        quantity REAL NOT NULL DEFAULT 0,
        PRIMARY KEY (product_id, store_id),
        FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE CASCADE,
        FOREIGN KEY (store_id) REFERENCES stores(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoice_settings (
        id INTEGER PRIMARY KEY CHECK (id = 1),
        default_currency_code TEXT NOT NULL DEFAULT 'SAR',
        default_tax_percent REAL NOT NULL DEFAULT 15,
        tax_enabled INTEGER NOT NULL DEFAULT 0,
        discount_enabled INTEGER NOT NULL DEFAULT 0,
        tax_after_discount INTEGER NOT NULL DEFAULT 0,
        multi_currency_enabled INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoices (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_number TEXT NOT NULL UNIQUE,
        invoice_type TEXT NOT NULL,
        invoice_mode TEXT NOT NULL DEFAULT 'items',
        payment_type TEXT NOT NULL,
        account_id INTEGER,
        cashbox_id INTEGER,
        store_id INTEGER,
        invoice_date TEXT NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'SAR',
        exchange_rate REAL NOT NULL DEFAULT 1,
        description TEXT NOT NULL DEFAULT '',
        subtotal REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        discount_percent REAL NOT NULL DEFAULT 0,
        tax_enabled INTEGER NOT NULL DEFAULT 0,
        tax_percent REAL NOT NULL DEFAULT 15,
        tax_after_discount INTEGER NOT NULL DEFAULT 0,
        multi_currency_enabled INTEGER NOT NULL DEFAULT 0,
        tax_amount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,
        paid_amount REAL NOT NULL DEFAULT 0,
        remaining_amount REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'saved',
        created_at TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts(id) ON DELETE SET NULL,
        FOREIGN KEY (cashbox_id) REFERENCES accounts(id) ON DELETE SET NULL,
        FOREIGN KEY (store_id) REFERENCES stores(id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS invoice_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        invoice_id INTEGER NOT NULL,
        product_id INTEGER,
        item_name TEXT NOT NULL,
        barcode TEXT NOT NULL DEFAULT '',
        currency_code TEXT NOT NULL DEFAULT 'SAR',
        quantity REAL NOT NULL DEFAULT 1,
        unit TEXT NOT NULL DEFAULT 'حبة',
        unit_factor REAL NOT NULL DEFAULT 1,
        unit_price REAL NOT NULL DEFAULT 0,
        discount_amount REAL NOT NULL DEFAULT 0,
        tax_percent REAL NOT NULL DEFAULT 0,
        tax_amount REAL NOT NULL DEFAULT 0,
        line_total REAL NOT NULL DEFAULT 0,
        description TEXT NOT NULL DEFAULT '',
        store_id INTEGER,
        FOREIGN KEY (invoice_id) REFERENCES invoices(id) ON DELETE CASCADE,
        FOREIGN KEY (product_id) REFERENCES products(id) ON DELETE SET NULL,
        FOREIGN KEY (store_id) REFERENCES stores(id) ON DELETE SET NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_invoices_date ON invoices(invoice_date)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_invoices_account ON invoices(account_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_invoice_items_invoice ON invoice_items(invoice_id)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_name ON products(name)',
    );
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_barcode ON products(barcode)',
    );

    final stores = await db.query('stores', columns: ['id'], limit: 1);
    if (stores.isEmpty) {
      await db.insert('stores', {
        'code': 'MAIN',
        'name': 'المخزن الرئيسي',
        'is_default': 1,
        'is_active': 1,
      });
    } else {
      final defaults = await db.query(
        'stores',
        columns: ['id'],
        where: 'is_default = 1',
        limit: 1,
      );
      if (defaults.isEmpty) {
        await db.update(
          'stores',
          {'is_default': 1},
          where: 'id = ?',
          whereArgs: [stores.first['id']],
        );
      }
    }

    await db.insert('invoice_settings', {
      'id': 1,
      'default_currency_code': 'SAR',
      'default_tax_percent': 15,
      'tax_enabled': 0,
      'discount_enabled': 0,
      'tax_after_discount': 0,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  static Future<void> upgradeToVersion5(Database db) async {
    final productColumns = await db.rawQuery('PRAGMA table_info(products)');
    final productNames = productColumns
        .map((row) => row['name'] as String)
        .toSet();

    if (!productNames.contains('currency_code')) {
      await db.execute(
        "ALTER TABLE products ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'SAR'",
      );
    }
    if (!productNames.contains('default_cashbox_id')) {
      await db.execute(
        'ALTER TABLE products ADD COLUMN default_cashbox_id INTEGER',
      );
    }
    if (!productNames.contains('default_store_id')) {
      await db.execute(
        'ALTER TABLE products ADD COLUMN default_store_id INTEGER',
      );
    }

    final settingColumns = await db.rawQuery(
      'PRAGMA table_info(invoice_settings)',
    );
    final settingNames = settingColumns
        .map((row) => row['name'] as String)
        .toSet();

    if (!settingNames.contains('multi_currency_enabled')) {
      await db.execute(
        'ALTER TABLE invoice_settings ADD COLUMN multi_currency_enabled INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  static Future<void> upgradeToVersion6(Database db) async {
    final invoiceColumns = await db.rawQuery('PRAGMA table_info(invoices)');
    final invoiceNames = invoiceColumns
        .map((row) => row['name'] as String)
        .toSet();

    if (!invoiceNames.contains('multi_currency_enabled')) {
      await db.execute(
        'ALTER TABLE invoices ADD COLUMN multi_currency_enabled INTEGER NOT NULL DEFAULT 0',
      );
    }

    final itemColumns = await db.rawQuery('PRAGMA table_info(invoice_items)');
    final itemNames = itemColumns.map((row) => row['name'] as String).toSet();

    if (!itemNames.contains('currency_code')) {
      await db.execute(
        "ALTER TABLE invoice_items ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'SAR'",
      );
    }
  }
}
