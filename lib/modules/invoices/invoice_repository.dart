import 'dart:math' as math;

import 'package:sqflite/sqflite.dart';

typedef InvoiceDatabaseProvider = Future<Database> Function();

class InvoiceAccountOption {
  const InvoiceAccountOption({
    required this.id,
    required this.code,
    required this.name,
  });

  final int id;
  final String code;
  final String name;
}

class InvoiceStoreOption {
  const InvoiceStoreOption({required this.id, required this.name});

  final int id;
  final String name;
}

class InvoiceFormOptions {
  const InvoiceFormOptions({
    required this.customers,
    required this.suppliers,
    required this.cashboxes,
    required this.stores,
    required this.defaultStoreId,
    required this.currencyCode,
    required this.taxPercent,
    required this.taxEnabled,
    required this.discountEnabled,
    required this.taxAfterDiscount,
    required this.multiCurrencyEnabled,
  });

  final List<InvoiceAccountOption> customers;
  final List<InvoiceAccountOption> suppliers;
  final List<InvoiceAccountOption> cashboxes;
  final List<InvoiceStoreOption> stores;
  final int? defaultStoreId;
  final String currencyCode;
  final double taxPercent;
  final bool taxEnabled;
  final bool discountEnabled;
  final bool taxAfterDiscount;
  final bool multiCurrencyEnabled;
}

class InvoiceLineDraft {
  const InvoiceLineDraft({
    this.productId,
    required this.itemName,
    this.barcode = '',
    this.quantity = 1,
    this.unit = 'حبة',
    this.unitFactor = 1,
    this.unitPrice = 0,
    this.discountAmount = 0,
    this.description = '',
    this.storeId,
    this.currencyCode = 'SAR',
  });

  final int? productId;
  final String itemName;
  final String barcode;
  final double quantity;
  final String unit;
  final double unitFactor;
  final double unitPrice;
  final double discountAmount;
  final String description;
  final int? storeId;
  final String currencyCode;

  double get subtotal => quantity * unitPrice;
  double get netBeforeInvoiceDiscount =>
      math.max(0, subtotal - discountAmount).toDouble();
}

class InvoiceDraft {
  const InvoiceDraft({
    required this.invoiceType,
    required this.paymentType,
    required this.invoiceDate,
    required this.items,
    this.invoiceMode = 'items',
    this.accountId,
    this.cashboxId,
    this.storeId,
    this.currencyCode = 'SAR',
    this.exchangeRate = 1,
    this.description = '',
    this.discountAmount = 0,
    this.discountPercent = 0,
    this.taxEnabled = false,
    this.taxPercent = 15,
    this.taxAfterDiscount = false,
    this.multiCurrencyEnabled = false,
    this.paidAmount = 0,
  });

  final String invoiceType;
  final String invoiceMode;
  final String paymentType;
  final int? accountId;
  final int? cashboxId;
  final int? storeId;
  final String invoiceDate;
  final String currencyCode;
  final double exchangeRate;
  final String description;
  final double discountAmount;
  final double discountPercent;
  final bool taxEnabled;
  final double taxPercent;
  final bool taxAfterDiscount;
  final bool multiCurrencyEnabled;
  final double paidAmount;
  final List<InvoiceLineDraft> items;
}

class InvoiceSaveResult {
  const InvoiceSaveResult({
    required this.id,
    required this.invoiceNumber,
    required this.subtotal,
    required this.discountAmount,
    required this.taxAmount,
    required this.total,
    required this.remainingAmount,
  });

  final int id;
  final String invoiceNumber;
  final double subtotal;
  final double discountAmount;
  final double taxAmount;
  final double total;
  final double remainingAmount;
}

class InvoiceRepository {
  InvoiceRepository(this.databaseProvider);

  final InvoiceDatabaseProvider databaseProvider;

  Future<List<InvoiceAccountOption>> _getAccountsBelow(
    DatabaseExecutor db,
    String rootCode,
  ) async {
    final roots = await db.query(
      'accounts',
      columns: ['id'],
      where: 'code = ? AND is_active = 1',
      whereArgs: [rootCode],
      limit: 1,
    );

    if (roots.isEmpty) return [];

    final rows = await db.rawQuery(
      '''
      WITH RECURSIVE account_tree(id, code, name, parent_id, is_active) AS (
        SELECT id, code, name, parent_id, is_active
        FROM accounts
        WHERE parent_id = ?

        UNION ALL

        SELECT a.id, a.code, a.name, a.parent_id, a.is_active
        FROM accounts a
        INNER JOIN account_tree t ON a.parent_id = t.id
      )
      SELECT id, code, name
      FROM account_tree
      WHERE is_active = 1
      ORDER BY code COLLATE NOCASE ASC
    ''',
      [roots.first['id']],
    );

    return rows.map((row) {
      return InvoiceAccountOption(
        id: row['id'] as int,
        code: row['code'] as String? ?? '',
        name: row['name'] as String? ?? '',
      );
    }).toList();
  }

  Future<InvoiceFormOptions> getFormOptions() async {
    final db = await databaseProvider();

    final customers = await _getAccountsBelow(db, '2000');
    final suppliers = await _getAccountsBelow(db, '3000');
    final cashboxes = await _getAccountsBelow(db, '4000');

    final storeRows = await db.query(
      'stores',
      columns: ['id', 'name', 'is_default'],
      where: 'is_active = 1',
      orderBy: 'is_default DESC, name COLLATE NOCASE ASC',
    );

    final stores = storeRows.map((row) {
      return InvoiceStoreOption(
        id: row['id'] as int,
        name: row['name'] as String? ?? '',
      );
    }).toList();

    int? defaultStoreId;
    for (final row in storeRows) {
      if ((row['is_default'] as int? ?? 0) == 1) {
        defaultStoreId = row['id'] as int;
        break;
      }
    }
    defaultStoreId ??= stores.isEmpty ? null : stores.first.id;

    final settingRows = await db.query(
      'invoice_settings',
      where: 'id = 1',
      limit: 1,
    );

    final settings = settingRows.isEmpty
        ? <String, Object?>{}
        : settingRows.first;

    return InvoiceFormOptions(
      customers: customers,
      suppliers: suppliers,
      cashboxes: cashboxes,
      stores: stores,
      defaultStoreId: defaultStoreId,
      currencyCode: settings['default_currency_code'] as String? ?? 'SAR',
      taxPercent: (settings['default_tax_percent'] as num?)?.toDouble() ?? 15,
      taxEnabled: (settings['tax_enabled'] as int? ?? 0) == 1,
      discountEnabled: (settings['discount_enabled'] as int? ?? 0) == 1,
      taxAfterDiscount: (settings['tax_after_discount'] as int? ?? 0) == 1,
      multiCurrencyEnabled:
          (settings['multi_currency_enabled'] as int? ?? 0) == 1,
    );
  }

  Future<List<Map<String, Object?>>> getInvoices({
    String search = '',
    String? invoiceType,
  }) async {
    final db = await databaseProvider();
    final conditions = <String>[];
    final arguments = <Object?>[];

    if (search.trim().isNotEmpty) {
      conditions.add('(i.invoice_number LIKE ? OR a.name LIKE ?)');
      final pattern = '%${search.trim()}%';
      arguments.addAll([pattern, pattern]);
    }

    if (invoiceType != null) {
      conditions.add('i.invoice_type = ?');
      arguments.add(invoiceType);
    }

    final where = conditions.isEmpty ? '' : 'WHERE ${conditions.join(' AND ')}';

    return db.rawQuery('''
      SELECT i.*, a.name AS account_name,
        (SELECT COUNT(*) FROM invoice_items d
         WHERE d.invoice_id = i.id) AS item_count
      FROM invoices i
      LEFT JOIN accounts a ON a.id = i.account_id
      $where
      ORDER BY i.id DESC
    ''', arguments);
  }

  Future<List<Map<String, Object?>>> getInvoiceItems(int invoiceId) async {
    final db = await databaseProvider();
    return db.query(
      'invoice_items',
      where: 'invoice_id = ?',
      whereArgs: [invoiceId],
      orderBy: 'id ASC',
    );
  }

  Future<InvoiceSaveResult> saveInvoice(InvoiceDraft draft) async {
    if (draft.invoiceType != 'sale' && draft.invoiceType != 'purchase') {
      throw ArgumentError('نوع الفاتورة غير صحيح.');
    }

    if (draft.items.isEmpty) {
      throw ArgumentError('أضف بندًا واحدًا على الأقل للفاتورة.');
    }

    if (draft.exchangeRate <= 0) {
      throw ArgumentError('سعر الصرف يجب أن يكون أكبر من صفر.');
    }

    if (draft.discountPercent < 0 || draft.discountPercent > 100) {
      throw ArgumentError('نسبة الخصم يجب أن تكون بين صفر و100.');
    }

    if (draft.taxPercent < 0 || draft.taxPercent > 100) {
      throw ArgumentError('نسبة الضريبة غير صحيحة.');
    }

    var subtotal = 0.0;
    var itemDiscountTotal = 0.0;

    for (final item in draft.items) {
      if (item.itemName.trim().isEmpty) {
        throw ArgumentError('اسم أحد البنود فارغ.');
      }
      if (item.quantity <= 0 || item.unitFactor <= 0) {
        throw ArgumentError('الكمية ومعامل الوحدة يجب أن يكونا أكبر من صفر.');
      }
      if (item.unitPrice < 0 || item.discountAmount < 0) {
        throw ArgumentError('السعر أو الخصم غير صحيح.');
      }
      if (item.discountAmount > item.subtotal) {
        throw ArgumentError('خصم أحد البنود أكبر من قيمته.');
      }

      subtotal += item.subtotal;
      itemDiscountTotal += item.discountAmount;
    }

    final baseAfterItemDiscount = math
        .max(0, subtotal - itemDiscountTotal)
        .toDouble();

    final requestedHeaderDiscount = draft.discountAmount > 0
        ? draft.discountAmount
        : baseAfterItemDiscount * draft.discountPercent / 100;

    if (requestedHeaderDiscount < 0) {
      throw ArgumentError('قيمة الخصم غير صحيحة.');
    }

    final headerDiscount = math.min(
      baseAfterItemDiscount,
      requestedHeaderDiscount,
    );

    final taxableBase = draft.taxAfterDiscount
        ? math.max(0, baseAfterItemDiscount - headerDiscount).toDouble()
        : baseAfterItemDiscount;

    final taxAmount = draft.taxEnabled
        ? taxableBase * draft.taxPercent / 100
        : 0.0;

    final total = math
        .max(0, baseAfterItemDiscount - headerDiscount + taxAmount)
        .toDouble();

    if (draft.paidAmount < 0 || draft.paidAmount > total + 0.000001) {
      throw ArgumentError('المبلغ المدفوع خارج نطاق إجمالي الفاتورة.');
    }

    final remaining = math.max(0, total - draft.paidAmount).toDouble();
    final now = DateTime.now();
    final timestamp = now.toIso8601String();
    final prefix = draft.invoiceType == 'sale' ? 'S' : 'P';
    final invoiceNumber = '$prefix-${now.microsecondsSinceEpoch}';

    final db = await databaseProvider();

    return db.transaction((txn) async {
      final invoiceId = await txn.insert('invoices', {
        'invoice_number': invoiceNumber,
        'invoice_type': draft.invoiceType,
        'invoice_mode': draft.invoiceMode,
        'payment_type': draft.paymentType,
        'account_id': draft.accountId,
        'cashbox_id': draft.cashboxId,
        'store_id': draft.storeId,
        'invoice_date': draft.invoiceDate,
        'currency_code': draft.currencyCode,
        'exchange_rate': draft.exchangeRate,
        'description': draft.description.trim(),
        'subtotal': subtotal,
        'discount_amount': headerDiscount,
        'discount_percent': draft.discountPercent,
        'tax_enabled': draft.taxEnabled ? 1 : 0,
        'tax_percent': draft.taxPercent,
        'tax_after_discount': draft.taxAfterDiscount ? 1 : 0,
        'multi_currency_enabled': draft.multiCurrencyEnabled ? 1 : 0,
        'tax_amount': taxAmount,
        'total': total,
        'paid_amount': draft.paidAmount,
        'remaining_amount': remaining,
        'status': 'saved',
        'created_at': timestamp,
      });

      for (final item in draft.items) {
        final itemBase = item.netBeforeInvoiceDiscount;
        final headerShare = baseAfterItemDiscount > 0
            ? headerDiscount * itemBase / baseAfterItemDiscount
            : 0.0;

        final itemTaxBase = draft.taxAfterDiscount
            ? math.max(0, itemBase - headerShare).toDouble()
            : itemBase;

        final itemTax = taxableBase > 0
            ? taxAmount * itemTaxBase / taxableBase
            : 0.0;

        final lineTotal = math
            .max(0, itemBase - headerShare + itemTax)
            .toDouble();

        final itemStoreId = item.storeId ?? draft.storeId;

        await txn.insert('invoice_items', {
          'invoice_id': invoiceId,
          'product_id': item.productId,
          'item_name': item.itemName.trim(),
          'barcode': item.barcode.trim(),
          'currency_code': item.currencyCode,
          'quantity': item.quantity,
          'unit': item.unit,
          'unit_factor': item.unitFactor,
          'unit_price': item.unitPrice,
          'discount_amount': item.discountAmount,
          'tax_percent': draft.taxEnabled ? draft.taxPercent : 0,
          'tax_amount': itemTax,
          'line_total': lineTotal,
          'description': item.description.trim(),
          'store_id': itemStoreId,
        });

        if (item.productId != null && itemStoreId != null) {
          final stockRows = await txn.query(
            'product_stocks',
            columns: ['quantity'],
            where: 'product_id = ? AND store_id = ?',
            whereArgs: [item.productId, itemStoreId],
            limit: 1,
          );

          final currentStock = stockRows.isEmpty
              ? 0.0
              : (stockRows.first['quantity'] as num).toDouble();

          final movement = item.quantity * item.unitFactor;
          final newStock = draft.invoiceType == 'purchase'
              ? currentStock + movement
              : currentStock - movement;

          await txn.insert('product_stocks', {
            'product_id': item.productId,
            'store_id': itemStoreId,
            'quantity': newStock,
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }

      return InvoiceSaveResult(
        id: invoiceId,
        invoiceNumber: invoiceNumber,
        subtotal: subtotal,
        discountAmount: headerDiscount,
        taxAmount: taxAmount,
        total: total,
        remainingAmount: remaining,
      );
    });
  }
}
